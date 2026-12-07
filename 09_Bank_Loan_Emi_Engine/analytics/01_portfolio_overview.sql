-- =====================================================================
-- 01 Portfolio overview at the reporting date
-- Skills: ROLLUP, weighted averages, FILTER, NULLIF
-- Business Q: How big is the live book, what does it earn, how long is left?
-- =====================================================================
SET search_path TO lending;

SELECT coalesce(product_code, '== TOTAL ==')                       AS product,
       COUNT(*)                                                    AS live_loans,
       round(SUM(pos) / 1e7, 2)                                    AS aum_cr,
       round(SUM(pos) * 100.0 / (SELECT SUM(pos) FROM v_current_book), 1) AS share_pct,
       round(SUM(annual_rate * pos) / NULLIF(SUM(pos), 0), 2)      AS wa_rate_pct,
       round(SUM((tenure_m - mob) * pos) / NULLIF(SUM(pos), 0), 1) AS wa_residual_tenure_m,
       round(AVG(principal))                                       AS avg_ticket,
       COUNT(*) FILTER (WHERE dpd > 0)                             AS delinquent_loans
FROM v_current_book
GROUP BY ROLLUP (product_code)
ORDER BY GROUPING(product_code), SUM(pos) DESC;
