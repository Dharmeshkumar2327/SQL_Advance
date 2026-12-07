-- =====================================================================
-- 12 Income recognition & provision movement (finance team view)
-- (a) Interest booked but not received on NPA accounts must be REVERSED
--     (RBI: income on NPAs is recognised only on cash basis).
-- (b) Provision walk: opening -> new NPAs -> increases -> releases -> closing
-- Skills: FULL OUTER JOIN between two month-ends, CASE-driven attribution
-- =====================================================================
SET search_path TO lending;

-- (a)
SELECT cb.product_code,
       COUNT(*)                                       AS npa_accounts,
       round(SUM(cb.pos) / 1e5, 2)                    AS npa_pos_lakh,
       round(SUM(cb.overdue_interest) / 1e5, 2)       AS interest_to_reverse_lakh,
       round(SUM(cb.provision_amount) / 1e5, 2)       AS provision_lakh
FROM v_current_book cb
WHERE cb.asset_classification >= 'SUBSTANDARD'
GROUP BY ROLLUP (cb.product_code)
ORDER BY cb.product_code NULLS LAST;

-- (b)
WITH prev AS (SELECT * FROM loan_month_end
              WHERE month_end = (date_trunc('month', fn_as_of()) - INTERVAL '1 day')::date),
     curr AS (SELECT * FROM loan_month_end WHERE month_end = fn_as_of()),
     j AS (
        SELECT coalesce(c.loan_id, p.loan_id)          AS loan_id,
               coalesce(p.provision_amount, 0)         AS opening,
               coalesce(c.provision_amount, 0)         AS closing,
               p.asset_classification                  AS cls_prev,
               c.asset_classification                  AS cls_curr
        FROM prev p FULL OUTER JOIN curr c USING (loan_id)
     )
SELECT step, round(coalesce(amount, 0) / 1e5, 2) AS lakh
FROM (
    SELECT 1 AS ord, 'Opening provision'                    AS step, SUM(opening) AS amount FROM j
    UNION ALL
    SELECT 2, '+ New NPAs (slipped this month)',
           SUM(closing - opening) FILTER (WHERE cls_curr >= 'SUBSTANDARD' AND (cls_prev IS NULL OR cls_prev < 'SUBSTANDARD')) FROM j
    UNION ALL
    SELECT 3, '+ Ageing / top-up on existing NPAs',
           SUM(closing - opening) FILTER (WHERE cls_curr >= 'SUBSTANDARD' AND cls_prev >= 'SUBSTANDARD') FROM j
    UNION ALL
    SELECT 4, '+/- Standard book (new loans, amortisation)',
           SUM(closing - opening) FILTER (WHERE coalesce(cls_curr, 'STANDARD') < 'SUBSTANDARD'
                                           AND coalesce(cls_prev, 'STANDARD') < 'SUBSTANDARD') FROM j
    UNION ALL
    SELECT 5, '- Upgrades / closures of NPAs',
           SUM(closing - opening) FILTER (WHERE cls_prev >= 'SUBSTANDARD' AND (cls_curr IS NULL OR cls_curr < 'SUBSTANDARD')) FROM j
    UNION ALL
    SELECT 6, 'Closing provision', SUM(closing) FROM j
) w
ORDER BY ord;
