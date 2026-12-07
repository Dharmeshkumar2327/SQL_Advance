-- =====================================================================
-- 05_snapshot_engine.sql  |  Month-end DPD, RBI IRACP classification,
--                            NPA stickiness and provisioning
--
-- RBI rules implemented (simplified for retail):
--   SMA-0 : 1-30 DPD     SMA-1 : 31-60 DPD     SMA-2 : 61-90 DPD
--   NPA   : > 90 DPD.  NPA date = oldest overdue due date + 90 days.
--   Upgrade from NPA only when ALL arrears are cleared (DPD back to 0),
--   per RBI's Nov-2021 IRACP clarification - partial payment that brings
--   DPD from 120 to 60 does NOT upgrade the account.
--   Sub-standard  : NPA < 12 months
--   Doubtful D1/D2/D3 : NPA 12-24 / 24-48 / > 48 months
--   Provisioning : Standard & SMA 0.40% | Sub-standard 15% (unsecured 25%)
--                  D1 25% | D2 40% | D3 100%  (unsecured doubtful 100%)
-- =====================================================================
SET search_path TO lending;

CREATE OR REPLACE FUNCTION fn_dpd_bucket(p_dpd INT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE WHEN p_dpd = 0   THEN '0 Current'
                WHEN p_dpd <= 30  THEN '1-30'
                WHEN p_dpd <= 60  THEN '31-60'
                WHEN p_dpd <= 90  THEN '61-90'
                WHEN p_dpd <= 180 THEN '91-180'
                WHEN p_dpd <= 365 THEN '181-365'
                ELSE '365+' END
$$;

-- Ordinal of the bucket (text buckets do not sort correctly)
CREATE OR REPLACE FUNCTION fn_dpd_bucket_rank(p_dpd INT)
RETURNS INT LANGUAGE sql IMMUTABLE AS $$
    SELECT width_bucket(p_dpd, ARRAY[1, 31, 61, 91, 181, 366])
$$;

CREATE OR REPLACE PROCEDURE sp_build_month_end_snapshots()
LANGUAGE plpgsql AS $$
BEGIN
    TRUNCATE loan_month_end;

    INSERT INTO loan_month_end
    WITH month_ends AS (
        SELECT (date_trunc('month', m) + INTERVAL '1 month - 1 day')::date AS month_end
        FROM generate_series(DATE '2024-01-01', fn_as_of(), INTERVAL '1 month') m
    ),
    book AS (                         -- loans alive at each month-end
        SELECT me.month_end, l.loan_id, l.principal, l.disbursed_on, p.is_secured
        FROM month_ends me
        JOIN loans l ON l.disbursed_on <= me.month_end
                    AND (l.closed_on IS NULL OR l.closed_on > me.month_end)
        JOIN loan_products p USING (product_code)
    ),
    principal_paid AS (
        SELECT b.month_end, b.loan_id,
               coalesce(SUM(pa.to_principal), 0) AS prin_paid
        FROM book b
        LEFT JOIN payment_allocations pa
               ON pa.loan_id = b.loan_id AND pa.allocated_on <= b.month_end
        GROUP BY b.month_end, b.loan_id
    ),
    overdue AS (                      -- instalments due but not fully paid at month-end
        SELECT b.month_end, b.loan_id,
               COUNT(*)                                   AS n_overdue,
               MIN(s.due_date)                            AS oldest_due,
               SUM(s.interest_part  - coalesce(pd.int_paid, 0))  AS od_interest,
               SUM(s.principal_part - coalesce(pd.prin_paid, 0)) AS od_principal
        FROM book b
        JOIN emi_schedule s
          ON s.loan_id = b.loan_id AND NOT s.is_cancelled AND s.due_date <= b.month_end
        JOIN installment_settlement st
          ON st.loan_id = s.loan_id AND st.installment_no = s.installment_no
         AND (st.paid_off_on IS NULL OR st.paid_off_on > b.month_end)
        LEFT JOIN LATERAL (
            SELECT SUM(to_interest) AS int_paid, SUM(to_principal) AS prin_paid
            FROM payment_allocations pa
            WHERE pa.loan_id = s.loan_id AND pa.installment_no = s.installment_no
              AND pa.allocated_on <= b.month_end
        ) pd ON TRUE
        GROUP BY b.month_end, b.loan_id
    ),
    raw AS (
        SELECT b.month_end, b.loan_id, b.is_secured,
               b.principal - pp.prin_paid                         AS pos,
               coalesce(o.od_principal, 0)                        AS od_principal,
               coalesce(o.od_interest, 0)                         AS od_interest,
               coalesce(o.n_overdue, 0)                           AS n_overdue,
               coalesce(b.month_end - o.oldest_due, 0)            AS dpd,
               o.oldest_due,
               (extract(year FROM age(date_trunc('month', b.month_end), date_trunc('month', b.disbursed_on))) * 12
                + extract(month FROM age(date_trunc('month', b.month_end), date_trunc('month', b.disbursed_on))))::int AS mob
        FROM book b
        JOIN principal_paid pp USING (month_end, loan_id)
        LEFT JOIN overdue o    USING (month_end, loan_id)
    ),
    -- ---- NPA stickiness via gaps-and-islands ----
    spells AS (
        SELECT *,
               -- a new "spell" starts every time the account is fully current
               COUNT(*) FILTER (WHERE dpd = 0) OVER (PARTITION BY loan_id ORDER BY month_end) AS spell_id
        FROM raw
    ),
    npa AS (
        SELECT *,
               MIN(CASE WHEN dpd > 90 THEN oldest_due + 90 END)
                   OVER (PARTITION BY loan_id, spell_id ORDER BY month_end) AS npa_since_calc
        FROM spells
    ),
    classified AS (
        SELECT *,
               CASE
                 WHEN npa_since_calc IS NOT NULL AND dpd > 0 THEN
                      CASE WHEN month_end < npa_since_calc + INTERVAL '12 months' THEN 'SUBSTANDARD'
                           WHEN month_end < npa_since_calc + INTERVAL '24 months' THEN 'DOUBTFUL-1'
                           WHEN month_end < npa_since_calc + INTERVAL '48 months' THEN 'DOUBTFUL-2'
                           ELSE 'DOUBTFUL-3' END
                 WHEN dpd = 0  THEN 'STANDARD'
                 WHEN dpd <= 30 THEN 'SMA-0'
                 WHEN dpd <= 60 THEN 'SMA-1'
                 ELSE 'SMA-2'
               END::asset_class AS cls
        FROM npa
    )
    SELECT month_end, loan_id, pos, od_principal, od_interest, n_overdue, dpd,
           fn_dpd_bucket(dpd),
           cls,
           CASE WHEN cls >= 'SUBSTANDARD' THEN npa_since_calc END,
           prov_pct,
           round(pos * prov_pct / 100, 2),
           mob
    FROM classified
    CROSS JOIN LATERAL (
        SELECT CASE
                 WHEN cls <= 'SMA-2'       THEN 0.40
                 WHEN cls = 'SUBSTANDARD'  THEN CASE WHEN is_secured THEN 15 ELSE 25 END
                 WHEN NOT is_secured       THEN 100
                 WHEN cls = 'DOUBTFUL-1'   THEN 25
                 WHEN cls = 'DOUBTFUL-2'   THEN 40
                 ELSE 100
               END::numeric AS prov_pct
    ) pr;
END $$;

CALL sp_build_month_end_snapshots();
ANALYZE loan_month_end;
