-- =====================================================================
-- 07 NACH bounce analytics
-- (a) Bounce rate by product x CIBIL band
-- (b) Longest run of CONSECUTIVE bounces per loan (gaps-and-islands):
--     row_number() - row_number() over the bounced subset is constant
--     inside an unbroken streak.
-- =====================================================================
SET search_path TO lending;

-- (a)
SELECT l.product_code,
       CASE WHEN c.cibil_score >= 780 THEN '780+'
            WHEN c.cibil_score >= 720 THEN '720-779'
            ELSE '<720' END                                               AS cibil_band,
       COUNT(*)                                                           AS presentations,
       round(100.0 * AVG((n.status = 'BOUNCED')::int), 2)                 AS bounce_rate_pct,
       mode() WITHIN GROUP (ORDER BY n.bounce_reason)                     AS top_reason
FROM nach_presentations n
JOIN loans l     USING (loan_id)
JOIN customers c USING (customer_id)
GROUP BY 1, 2
ORDER BY 1, 2;

-- (b)
WITH seq AS (
    SELECT loan_id, installment_no, status,
           installment_no - ROW_NUMBER() OVER (PARTITION BY loan_id, status ORDER BY installment_no) AS island
    FROM nach_presentations
),
streaks AS (
    SELECT loan_id, MIN(installment_no) AS from_inst, MAX(installment_no) AS to_inst, COUNT(*) AS streak_len
    FROM seq WHERE status = 'BOUNCED'
    GROUP BY loan_id, island
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY streak_len DESC, from_inst DESC) AS rn
    FROM streaks
)
SELECT r.loan_id, v.full_name, v.product_code, v.cibil_score,
       r.streak_len AS longest_bounce_streak, r.from_inst, r.to_inst,
       v.status AS loan_status, v.dpd AS current_dpd, v.asset_classification
FROM ranked r
JOIN v_loan_360 v USING (loan_id)
WHERE r.rn = 1 AND r.streak_len >= 3
ORDER BY r.streak_len DESC, v.dpd DESC NULLS LAST
LIMIT 15;
