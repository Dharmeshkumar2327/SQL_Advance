-- =====================================================================
-- 11 Prepayment / foreclosure analysis
-- What share of each product forecloses, how early, and how much
-- future interest income the lender gave up?
-- Skills: anti-join style FILTER, interval maths, SUM over cancelled rows
-- =====================================================================
SET search_path TO lending;

WITH fc AS (
    SELECT l.loan_id, l.product_code, l.principal, l.tenure_m, l.disbursed_on, l.closed_on,
           p.amount AS foreclosure_amount,
           (SELECT SUM(interest_part) FROM emi_schedule s
             WHERE s.loan_id = l.loan_id AND s.is_cancelled)          AS interest_forgone,
           (SELECT COUNT(*) FROM emi_schedule s
             WHERE s.loan_id = l.loan_id AND NOT s.is_cancelled)      AS emis_paid
    FROM loans l
    JOIN payments p ON p.loan_id = l.loan_id AND p.ptype = 'FORECLOSURE'
)
SELECT pr.product_name,
       (SELECT COUNT(*) FROM loans x WHERE x.product_code = pr.product_code)                  AS loans_booked,
       COUNT(fc.loan_id)                                                                      AS foreclosed,
       round(100.0 * COUNT(fc.loan_id) / (SELECT COUNT(*) FROM loans x WHERE x.product_code = pr.product_code), 2) AS foreclosure_rate_pct,
       round(AVG(fc.emis_paid), 1)                                                            AS avg_emis_before_fc,
       round(AVG(100.0 * fc.emis_paid / fc.tenure_m), 1)                                      AS avg_pct_tenure_run,
       round(SUM(fc.foreclosure_amount) / 1e5, 1)                                             AS principal_prepaid_lakh,
       round(SUM(fc.interest_forgone) / 1e5, 1)                                               AS interest_forgone_lakh
FROM loan_products pr
LEFT JOIN fc ON fc.product_code = pr.product_code
GROUP BY pr.product_code, pr.product_name
ORDER BY foreclosure_rate_pct DESC;
