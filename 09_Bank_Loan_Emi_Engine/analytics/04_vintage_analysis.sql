-- =====================================================================
-- 04 Vintage (cohort) analysis - the #1 chart in any credit-risk review
-- % of disbursed amount that has EVER been 30+ DPD by a given MOB,
-- per disbursal quarter. Only cohorts old enough for the MOB are shown.
-- Skills: running MAX (ever-flag), cohort pivot with FILTER, NULL masking
-- =====================================================================
SET search_path TO lending;

WITH ever AS (
    SELECT me.loan_id, me.mob,
           MAX((me.dpd > 30)::int) OVER (PARTITION BY me.loan_id ORDER BY me.month_end) AS ever30
    FROM loan_month_end me
),
cohort AS (
    SELECT l.loan_id, l.principal,
           to_char(date_trunc('quarter', l.disbursed_on), 'YYYY-"Q"Q') AS vintage,
           (extract(year FROM age(date_trunc('month', fn_as_of()), date_trunc('month', l.disbursed_on))) * 12
            + extract(month FROM age(date_trunc('month', fn_as_of()), date_trunc('month', l.disbursed_on))))::int AS max_mob
    FROM loans l
),
grid AS (
    SELECT c.vintage, c.loan_id, c.principal, c.max_mob, m.mob_point,
           -- a loan that closed early keeps its last known flag
           (SELECT e.ever30 FROM ever e
             WHERE e.loan_id = c.loan_id AND e.mob <= m.mob_point
             ORDER BY e.mob DESC LIMIT 1) AS ever30
    FROM cohort c
    CROSS JOIN (VALUES (3), (6), (9), (12), (18)) m(mob_point)
)
SELECT vintage,
       COUNT(DISTINCT loan_id)                                      AS loans,
       round(SUM(principal) FILTER (WHERE mob_point = 3) / 1e7, 2)  AS disbursed_cr,
       round(100.0 * SUM(principal * ever30) FILTER (WHERE mob_point = 3  AND max_mob >= 3)
                   / NULLIF(SUM(principal) FILTER (WHERE mob_point = 3  AND max_mob >= 3), 0), 2)  AS "MOB3",
       round(100.0 * SUM(principal * ever30) FILTER (WHERE mob_point = 6  AND max_mob >= 6)
                   / NULLIF(SUM(principal) FILTER (WHERE mob_point = 6  AND max_mob >= 6), 0), 2)  AS "MOB6",
       round(100.0 * SUM(principal * ever30) FILTER (WHERE mob_point = 9  AND max_mob >= 9)
                   / NULLIF(SUM(principal) FILTER (WHERE mob_point = 9  AND max_mob >= 9), 0), 2)  AS "MOB9",
       round(100.0 * SUM(principal * ever30) FILTER (WHERE mob_point = 12 AND max_mob >= 12)
                   / NULLIF(SUM(principal) FILTER (WHERE mob_point = 12 AND max_mob >= 12), 0), 2) AS "MOB12",
       round(100.0 * SUM(principal * ever30) FILTER (WHERE mob_point = 18 AND max_mob >= 18)
                   / NULLIF(SUM(principal) FILTER (WHERE mob_point = 18 AND max_mob >= 18), 0), 2) AS "MOB18"
FROM grid
GROUP BY vintage
ORDER BY vintage;
