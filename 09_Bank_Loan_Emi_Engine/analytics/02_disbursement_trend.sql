-- =====================================================================
-- 02 Monthly disbursement trend
-- Skills: generate_series (gap filling), LAG, moving average frame,
--         running total partitioned by year
-- =====================================================================
SET search_path TO lending;

WITH months AS (
    SELECT m::date AS month
    FROM generate_series(DATE '2024-01-01', (SELECT date_trunc('month', MAX(disbursed_on)) FROM loans), INTERVAL '1 month') m
),
monthly AS (
    SELECT m.month,
           COUNT(l.loan_id)                         AS loans,
           coalesce(SUM(l.principal), 0)            AS disbursed
    FROM months m
    LEFT JOIN loans l ON date_trunc('month', l.disbursed_on) = m.month
    GROUP BY m.month
)
SELECT to_char(month, 'Mon-YY')                                                   AS mon,
       loans,
       round(disbursed / 1e5, 1)                                                  AS disbursed_lakh,
       round(100.0 * (disbursed - LAG(disbursed) OVER w) / NULLIF(LAG(disbursed) OVER w, 0), 1) AS mom_growth_pct,
       round(AVG(disbursed) OVER (w ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) / 1e5, 1) AS ma3_lakh,
       round(SUM(disbursed) OVER (PARTITION BY date_part('year', month) ORDER BY month) / 1e7, 2) AS ytd_cr
FROM monthly
WINDOW w AS (ORDER BY month)
ORDER BY month;
