-- =====================================================================
-- 05 Roll-rate (transition) matrix: where did each DPD bucket go next month?
-- Pooled over the last 6 month-on-month transitions. Loans that closed
-- are shown as 'Closed'. Rows add to 100%.
-- Skills: LEAD, self-referencing transitions, percentage of row total
-- =====================================================================
SET search_path TO lending;

WITH t AS (
    SELECT me.loan_id, me.month_end,
           me.dpd_bucket AS from_bucket,
           coalesce(nx.dpd_bucket, 'Closed') AS to_bucket
    FROM loan_month_end me
    LEFT JOIN loan_month_end nx
           ON nx.loan_id = me.loan_id
          AND nx.month_end = (date_trunc('month', me.month_end) + INTERVAL '2 month - 1 day')::date
    WHERE me.month_end >  fn_as_of() - INTERVAL '7 months'
      AND me.month_end <  fn_as_of()
),
agg AS (
    SELECT from_bucket, to_bucket, COUNT(*) AS n,
           SUM(COUNT(*)) OVER (PARTITION BY from_bucket) AS row_total
    FROM t GROUP BY from_bucket, to_bucket
)
SELECT from_bucket,
       MAX(row_total)                                                            AS accounts,
       round(100.0 * SUM(n) FILTER (WHERE to_bucket = '0 Current') / MAX(row_total), 1) AS "→Current",
       round(100.0 * SUM(n) FILTER (WHERE to_bucket = '1-30')      / MAX(row_total), 1) AS "→1-30",
       round(100.0 * SUM(n) FILTER (WHERE to_bucket = '31-60')     / MAX(row_total), 1) AS "→31-60",
       round(100.0 * SUM(n) FILTER (WHERE to_bucket = '61-90')     / MAX(row_total), 1) AS "→61-90",
       round(100.0 * SUM(n) FILTER (WHERE to_bucket IN ('91-180','181-365','365+')) / MAX(row_total), 1) AS "→90+",
       round(100.0 * SUM(n) FILTER (WHERE to_bucket = 'Closed')    / MAX(row_total), 1) AS "→Closed"
FROM agg
GROUP BY from_bucket
ORDER BY array_position(ARRAY['0 Current','1-30','31-60','61-90','91-180','181-365','365+'], from_bucket);
