-- =====================================================================
-- 13 Customer statement of account (bank-passbook style)
-- Debits (EMI due) and credits (payments) on one timeline with a
-- running balance. Change the loan_id in the params CTE.
-- Skills: UNION ALL ledger, running SUM window, ordering ties
-- =====================================================================
SET search_path TO lending;

WITH params AS (
    -- pick the NPA account with the highest POS by default
    SELECT coalesce(
        NULL::int,                                    -- <- put a loan_id here
        (SELECT loan_id FROM v_current_book WHERE asset_classification >= 'SUBSTANDARD'
         ORDER BY pos DESC LIMIT 1)) AS loan_id
),
ledger AS (
    SELECT s.due_date AS txn_date, 0 AS seq, 'EMI #' || s.installment_no || ' due' AS narration,
           s.emi_amount AS debit, 0::numeric AS credit
    FROM emi_schedule s, params
    WHERE s.loan_id = params.loan_id AND NOT s.is_cancelled AND s.due_date <= fn_as_of()
    UNION ALL
    SELECT p.paid_on, 2, p.ptype || ' via ' || p.mode || ' (' || p.utr_ref || ')', 0, p.amount
    FROM payments p, params
    WHERE p.loan_id = params.loan_id
    UNION ALL
    SELECT n.presented_on, 1, 'NACH bounced: ' || n.bounce_reason, 0, 0
    FROM nach_presentations n, params
    WHERE n.loan_id = params.loan_id AND n.status = 'BOUNCED'
)
SELECT (SELECT loan_id FROM params) AS loan_id,
       txn_date, narration, debit, credit,
       SUM(debit - credit) OVER (ORDER BY txn_date, seq ROWS UNBOUNDED PRECEDING) AS amount_overdue
FROM ledger
ORDER BY txn_date, seq;
