-- =====================================================================
-- 08 Early Warning Signals (EWS) on accounts that are still STANDARD
-- Signals over the last 6 due instalments:
--   S1 delay trend  : REGR_SLOPE(days_late, installment_no) > 2 days/inst
--   S2 recent bounce: >= 2 NACH bounces in last 3 presentations
--   S3 part payment : any part-paid instalment
--   S4 high FOIR    : FOIR at sanction > 50%
-- Risk score = weighted sum; top accounts go to the collections queue.
-- =====================================================================
SET search_path TO lending;

WITH last6 AS (
    SELECT v.loan_id, v.installment_no, v.status,
           coalesce(v.days_late, fn_as_of() - v.due_date) AS days_late,
           ROW_NUMBER() OVER (PARTITION BY v.loan_id ORDER BY v.installment_no DESC) AS rn
    FROM v_installment_status v
    WHERE v.status NOT IN ('NOT_DUE','CANCELLED')
),
trend AS (
    SELECT loan_id,
           round(REGR_SLOPE(days_late, installment_no)::numeric, 2) AS delay_slope,
           round(AVG(days_late), 1)                                 AS avg_delay,
           bool_or(status = 'PART_PAID')                            AS has_part_paid
    FROM last6 WHERE rn <= 6
    GROUP BY loan_id
    HAVING COUNT(*) >= 4
),
bounce AS (
    SELECT loan_id, COUNT(*) FILTER (WHERE status = 'BOUNCED') AS bounces_last3
    FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY installment_no DESC) rn
          FROM nach_presentations) x
    WHERE rn <= 3
    GROUP BY loan_id
),
foir AS (
    SELECT l.loan_id,
           round(100.0 * (a.existing_emi + l.emi_amount) / c.monthly_income, 1) AS foir_pct
    FROM loans l JOIN loan_applications a USING (application_id) JOIN customers c ON c.customer_id = l.customer_id
),
scored AS (
    SELECT cb.loan_id, cb.product_code, cb.pos, t.delay_slope, t.avg_delay, b.bounces_last3, f.foir_pct,
           (t.delay_slope > 2)::int     * 40 +
           (b.bounces_last3 >= 2)::int  * 30 +
           t.has_part_paid::int         * 20 +
           (f.foir_pct > 50)::int       * 10  AS ews_score
    FROM v_current_book cb
    JOIN trend  t USING (loan_id)
    JOIN bounce b USING (loan_id)
    JOIN foir   f USING (loan_id)
    WHERE cb.asset_classification = 'STANDARD'
)
SELECT *,
       CASE WHEN ews_score >= 70 THEN 'RED' WHEN ews_score >= 40 THEN 'AMBER' ELSE 'GREEN' END AS ews_flag
FROM scored
WHERE ews_score >= 40
ORDER BY ews_score DESC, pos DESC
LIMIT 20;

-- Back-test: did last quarter's RED/AMBER flags actually predict slippage?
-- (Re-run the same idea at month-end T-3 and check DPD at reporting date.)
WITH t3 AS (SELECT (date_trunc('month', fn_as_of()) - INTERVAL '2 months' - INTERVAL '1 day')::date AS d),  -- 3 month-ends back
hist AS (
    SELECT me.loan_id,
           bool_or(n.status = 'BOUNCED') FILTER (WHERE n.presented_on > t3.d - 90) AS bounced_q,
           MAX(me.dpd) AS dpd_then
    FROM loan_month_end me
    CROSS JOIN t3
    JOIN nach_presentations n ON n.loan_id = me.loan_id AND n.presented_on <= t3.d
    WHERE me.month_end = t3.d AND me.dpd = 0
    GROUP BY me.loan_id
)
SELECT h.bounced_q                                      AS had_bounce_in_prior_qtr,
       COUNT(*)                                         AS standard_accounts_at_t3,
       round(100.0 * AVG((cb.dpd > 30)::int), 2)        AS pct_30plus_today
FROM hist h
JOIN v_current_book cb USING (loan_id)
GROUP BY 1
ORDER BY 1;
