-- =====================================================================
-- 06 Collection efficiency (CE) by month
--   Current CE  = money received in the month against dues of that month
--                 / dues of that month
--   Overall CE  = all money received in the month (incl. arrears)
--                 / (dues of the month + opening arrears)
-- Skills: date bucketing, multiple aggregate CTEs, LEFT JOIN on month grid
-- =====================================================================
SET search_path TO lending;

WITH months AS (
    SELECT m::date AS m_start, (m + INTERVAL '1 month - 1 day')::date AS m_end
    FROM generate_series(DATE '2024-06-01', date_trunc('month', fn_as_of()), INTERVAL '1 month') m
),
demand AS (
    SELECT mo.m_start, SUM(s.emi_amount) AS demand
    FROM months mo
    JOIN emi_schedule s ON s.due_date BETWEEN mo.m_start AND mo.m_end AND NOT s.is_cancelled
    GROUP BY mo.m_start
),
current_coll AS (
    SELECT mo.m_start, SUM(pa.to_interest + pa.to_principal) AS collected_current
    FROM months mo
    JOIN emi_schedule s         ON s.due_date BETWEEN mo.m_start AND mo.m_end AND NOT s.is_cancelled
    JOIN payment_allocations pa ON pa.loan_id = s.loan_id AND pa.installment_no = s.installment_no
                               AND pa.allocated_on <= mo.m_end
    GROUP BY mo.m_start
),
all_coll AS (
    SELECT mo.m_start, SUM(p.amount) AS collected_all
    FROM months mo JOIN payments p ON p.paid_on BETWEEN mo.m_start AND mo.m_end AND p.ptype = 'EMI'
    GROUP BY mo.m_start
),
arrears AS (     -- overdue amount sitting on the books at the previous month-end
    SELECT mo.m_start, SUM(me.overdue_principal + me.overdue_interest) AS opening_arrears
    FROM months mo JOIN loan_month_end me ON me.month_end = mo.m_start - 1
    GROUP BY mo.m_start
)
SELECT to_char(mo.m_start, 'Mon-YY')                                              AS mon,
       round(d.demand / 1e5, 1)                                                   AS demand_lakh,
       round(coalesce(a.opening_arrears, 0) / 1e5, 1)                             AS opening_arrears_lakh,
       round(100.0 * c.collected_current / d.demand, 2)                           AS current_ce_pct,
       round(100.0 * ac.collected_all / (d.demand + coalesce(a.opening_arrears, 0)), 2) AS overall_ce_pct
FROM months mo
JOIN demand d            USING (m_start)
LEFT JOIN current_coll c USING (m_start)
LEFT JOIN all_coll ac    USING (m_start)
LEFT JOIN arrears a      USING (m_start)
ORDER BY mo.m_start;
