-- =====================================================================
-- 14 Collections effectiveness: which action / which agent actually cures?
-- Outcome of an action = DPD bucket at the NEXT month-end:
--   CURED   -> back to 0 DPD     ROLLED BACK -> lower DPD (but > 0)
--   STABLE  -> same bucket       ROLLED FWD  -> worse bucket
-- Skills: correlated next-row lookup, CASE outcome classification,
--         DENSE_RANK within region, HAVING with minimum sample size
-- =====================================================================
SET search_path TO lending;

WITH outcome AS (
    SELECT ca.action_id, ca.loan_id, ca.action_type, ca.agent_id, ca.dpd_at_action,
           nx.dpd AS dpd_next,
           CASE WHEN nx.loan_id IS NULL           THEN 'CLOSED'
                WHEN nx.dpd = 0                    THEN 'CURED'
                WHEN fn_dpd_bucket_rank(nx.dpd) < fn_dpd_bucket_rank(ca.dpd_at_action) THEN 'ROLLED_BACK'
                WHEN fn_dpd_bucket_rank(nx.dpd) = fn_dpd_bucket_rank(ca.dpd_at_action) THEN 'STABLE'
                ELSE 'ROLLED_FWD' END AS result
    FROM collection_actions ca
    LEFT JOIN loan_month_end nx
           ON nx.loan_id = ca.loan_id
          AND nx.month_end = (date_trunc('month', ca.action_date) + INTERVAL '1 month - 1 day')::date
    WHERE ca.action_date < date_trunc('month', fn_as_of())       -- outcome must be observable
)
-- (a) by action type
SELECT action_type,
       COUNT(*)                                                         AS actions,
       round(100.0 * AVG((result = 'CURED')::int), 1)                   AS cure_pct,
       round(100.0 * AVG((result IN ('CURED','ROLLED_BACK'))::int), 1)  AS improved_pct,
       round(100.0 * AVG((result = 'ROLLED_FWD')::int), 1)              AS rolled_fwd_pct
FROM outcome
GROUP BY action_type
ORDER BY MIN(dpd_at_action);

-- (b) agent league table on early-bucket work (SMS / tele-call / field visit)
WITH outcome AS (
    SELECT ca.agent_id,
           (nx.dpd = 0) AS cured
    FROM collection_actions ca
    JOIN loan_month_end nx
      ON nx.loan_id = ca.loan_id
     AND nx.month_end = (date_trunc('month', ca.action_date) + INTERVAL '1 month - 1 day')::date
    WHERE ca.dpd_at_action <= 60
)
SELECT a.region, a.agent_name,
       COUNT(*)                                       AS cases,
       round(100.0 * AVG(o.cured::int), 1)            AS cure_pct,
       DENSE_RANK() OVER (PARTITION BY a.region ORDER BY AVG(o.cured::int) DESC) AS rank_in_region
FROM outcome o JOIN collection_agents a USING (agent_id)
GROUP BY a.region, a.agent_name
HAVING COUNT(*) >= 10
ORDER BY a.region, rank_in_region;
