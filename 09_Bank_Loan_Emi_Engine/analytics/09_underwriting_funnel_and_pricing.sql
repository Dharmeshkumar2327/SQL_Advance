-- =====================================================================
-- 09 Underwriting funnel & risk-based pricing check
-- (a) Funnel: applications -> rejection reason -> approval rate by CIBIL band
-- (b) Did pricing compensate for risk? Compare rate charged with realised
--     NPA rate and expected loss per band (risk-adjusted yield).
-- Skills: GROUPING SETS, width_bucket, PERCENTILE_CONT
-- =====================================================================
SET search_path TO lending;

-- (a)
SELECT CASE WHEN GROUPING(band) = 1 THEN 'ALL' ELSE band END                  AS cibil_band,
       COUNT(*)                                                               AS applications,
       round(100.0 * AVG((status = 'APPROVED')::int), 1)                      AS approval_pct,
       COUNT(*) FILTER (WHERE decision_reason LIKE 'R1%')                     AS r1_cibil,
       COUNT(*) FILTER (WHERE decision_reason LIKE 'R3%')                     AS r3_ltv,
       COUNT(*) FILTER (WHERE decision_reason LIKE 'R4%')                     AS r4_foir,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY requested_amount)          AS median_ask
FROM (
    SELECT a.*, (ARRAY['<680','680-719','720-759','760-799','800+'])
                [width_bucket(c.cibil_score, ARRAY[680,720,760,800]) + 1] AS band
    FROM loan_applications a JOIN customers c USING (customer_id)
) x
GROUP BY GROUPING SETS ((band), ())
ORDER BY GROUPING(band), band;

-- (b)
WITH book AS (
    SELECT l.loan_id, l.principal, l.annual_rate, p.is_secured,
           (ARRAY['680-719','720-759','760-799','800+'])[width_bucket(c.cibil_score, ARRAY[720,760,800]) + 1] AS band,
           EXISTS (SELECT 1 FROM loan_month_end me
                   WHERE me.loan_id = l.loan_id AND me.asset_classification >= 'SUBSTANDARD') AS ever_npa
    FROM loans l
    JOIN customers c     USING (customer_id)
    JOIN loan_products p USING (product_code)
)
SELECT band,
       COUNT(*)                                                        AS loans,
       round(SUM(annual_rate * principal) / SUM(principal), 2)        AS wa_rate_pct,
       round(100.0 * SUM(principal) FILTER (WHERE ever_npa) / SUM(principal), 2) AS ever_npa_pct,
       -- crude annualised expected loss: NPA% x LGD (35% secured / 65% unsecured)
       round(100.0 * SUM(principal * ever_npa::int * CASE WHEN is_secured THEN .35 ELSE .65 END)
             / SUM(principal), 2)                                     AS exp_loss_pct,
       round(SUM(annual_rate * principal) / SUM(principal)
             - 100.0 * SUM(principal * ever_npa::int * CASE WHEN is_secured THEN .35 ELSE .65 END)
               / SUM(principal), 2)                                   AS risk_adj_yield_pct
FROM book
GROUP BY band
ORDER BY band;
