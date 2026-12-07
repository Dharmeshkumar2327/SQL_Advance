-- =====================================================================
-- 06_collections_and_views.sql  |  Collection actions + reporting views
-- =====================================================================
SET search_path TO lending;

-- ---------- Collection strategy: action depends on DPD and security ----------
-- One action per delinquent loan per month, 3 days after month-end,
-- assigned to an agent of the loan's branch region.
INSERT INTO collection_actions (loan_id, action_date, dpd_at_action, action_type, agent_id)
SELECT me.loan_id,
       me.month_end + 3,
       me.dpd,
       CASE WHEN me.dpd <= 30 AND me.pos < 200000 THEN 'SMS_REMINDER'   -- low ticket: digital nudge
            WHEN me.dpd <= 30  THEN 'TELE_CALL'
            WHEN me.dpd <= 60  THEN 'FIELD_VISIT'
            WHEN me.dpd <= 90  THEN 'DEMAND_NOTICE'
            WHEN p.is_secured AND p.product_code IN ('HOME') THEN 'SARFAESI_13_2'
            ELSE 'LEGAL_NOTICE' END,
       ag.agent_id
FROM loan_month_end me
JOIN loans l          USING (loan_id)
JOIN loan_products p  USING (product_code)
JOIN branches b       USING (branch_id)
CROSS JOIN LATERAL (
    SELECT agent_id
    FROM collection_agents a
    WHERE a.region = b.region
    ORDER BY fn_rand('agt' || me.loan_id || a.agent_id)
    LIMIT 1
) ag
WHERE me.dpd > 0
  AND me.month_end + 3 <= fn_as_of();

-- ---------- View: instalment status as of the reporting date ----------
CREATE OR REPLACE VIEW v_installment_status AS
SELECT s.loan_id, s.installment_no, s.due_date, s.emi_amount,
       st.amount_paid, st.paid_off_on,
       CASE WHEN s.is_cancelled                    THEN 'CANCELLED'
            WHEN st.paid_off_on IS NOT NULL
             AND st.paid_off_on <= s.due_date      THEN 'PAID_ON_TIME'
            WHEN st.paid_off_on IS NOT NULL        THEN 'PAID_LATE'
            WHEN s.due_date > fn_as_of()           THEN 'NOT_DUE'
            WHEN st.amount_paid > 0                THEN 'PART_PAID'
            ELSE 'UNPAID' END                      AS status,
       CASE WHEN st.paid_off_on IS NOT NULL THEN greatest(st.paid_off_on - s.due_date, 0) END AS days_late
FROM emi_schedule s
LEFT JOIN installment_settlement st USING (loan_id, installment_no);

-- ---------- View: latest book (reporting month-end) ----------
CREATE OR REPLACE VIEW v_current_book AS
SELECT me.*, l.customer_id, l.product_code, l.branch_id, l.officer_id,
       l.principal, l.annual_rate, l.tenure_m, l.emi_amount, l.disbursed_on, p.is_secured
FROM loan_month_end me
JOIN loans l         USING (loan_id)
JOIN loan_products p USING (product_code)
WHERE me.month_end = fn_as_of();

-- ---------- View: Loan 360 - one row per loan ----------
CREATE OR REPLACE VIEW v_loan_360 AS
SELECT l.loan_id, l.status, c.customer_id, c.full_name, c.cibil_score, c.employment,
       l.product_code, b.branch_name, o.officer_name,
       l.principal, l.annual_rate, l.tenure_m, l.emi_amount, l.disbursed_on, l.closed_on,
       cb.pos, cb.dpd, cb.asset_classification, cb.provision_amount,
       agg.instalments_due, agg.paid_on_time, agg.paid_late, agg.unpaid,
       agg.max_days_late,
       nb.bounces
FROM loans l
JOIN customers c      USING (customer_id)
JOIN branches b       USING (branch_id)
JOIN loan_officers o  USING (officer_id)
LEFT JOIN v_current_book cb USING (loan_id)
LEFT JOIN LATERAL (
    SELECT COUNT(*) FILTER (WHERE status NOT IN ('NOT_DUE','CANCELLED')) AS instalments_due,
           COUNT(*) FILTER (WHERE status = 'PAID_ON_TIME')                AS paid_on_time,
           COUNT(*) FILTER (WHERE status = 'PAID_LATE')                   AS paid_late,
           COUNT(*) FILTER (WHERE status IN ('UNPAID','PART_PAID'))       AS unpaid,
           MAX(days_late)                                                 AS max_days_late
    FROM v_installment_status v WHERE v.loan_id = l.loan_id
) agg ON TRUE
LEFT JOIN LATERAL (
    SELECT COUNT(*) FILTER (WHERE status = 'BOUNCED') AS bounces
    FROM nach_presentations n WHERE n.loan_id = l.loan_id
) nb ON TRUE;

ANALYZE collection_actions;
