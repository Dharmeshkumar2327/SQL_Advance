-- =====================================================================
-- tests/test_integrity.sql  |  Assertions - any failure raises an error
-- =====================================================================
SET search_path TO lending;
SET client_min_messages = notice;

CREATE OR REPLACE PROCEDURE assert_zero(p_name TEXT, p_sql TEXT)
LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
    EXECUTE p_sql INTO n;
    IF n <> 0 THEN
        RAISE EXCEPTION 'FAIL  %  (% offending rows)', p_name, n;
    END IF;
    RAISE NOTICE 'PASS  %', p_name;
END $$;

-- T1: EMI formula against a known value (1,00,000 @ 12% for 12 months = 8,884.88)
CALL assert_zero('T01 EMI formula',
 $q$ SELECT (fn_emi(100000, 12, 12) <> 8884.88)::int $q$);

-- T2: schedule principal adds up to the loan amount
CALL assert_zero('T02 schedule principal = loan principal',
 $q$ SELECT COUNT(*) FROM loans l
     JOIN (SELECT loan_id, SUM(principal_part) sp FROM emi_schedule GROUP BY loan_id) s USING (loan_id)
     WHERE s.sp <> l.principal $q$);

-- T3: last instalment closes the loan at exactly zero
CALL assert_zero('T03 final closing balance = 0',
 $q$ SELECT COUNT(*) FROM emi_schedule s JOIN loans l USING (loan_id)
     WHERE s.installment_no = l.tenure_m AND s.closing_balance <> 0 $q$);

-- T4: balance chain - opening(n) = closing(n-1)
CALL assert_zero('T04 opening = previous closing',
 $q$ SELECT COUNT(*) FROM (
       SELECT opening_balance, LAG(closing_balance) OVER (PARTITION BY loan_id ORDER BY installment_no) prev
       FROM emi_schedule) x
     WHERE prev IS NOT NULL AND prev <> opening_balance $q$);

-- T5: every rupee of every payment is allocated
CALL assert_zero('T05 payments fully allocated',
 $q$ SELECT COUNT(*) FROM payments p
     LEFT JOIN (SELECT payment_id, SUM(to_interest + to_principal) a FROM payment_allocations GROUP BY 1) x USING (payment_id)
     WHERE coalesce(x.a, 0) <> p.amount $q$);

-- T6: no instalment receives more than its EMI (excluding foreclosure principal)
CALL assert_zero('T06 no over-allocation per instalment',
 $q$ SELECT COUNT(*) FROM installment_settlement st JOIN emi_schedule s USING (loan_id, installment_no)
     WHERE st.amount_paid > s.emi_amount $q$);

-- T7: interest is cleared before principal inside an instalment
CALL assert_zero('T07 interest-first appropriation',
 $q$ SELECT COUNT(*) FROM (
       SELECT loan_id, installment_no, SUM(to_interest) i, SUM(to_principal) p
       FROM payment_allocations GROUP BY 1, 2) a
     JOIN emi_schedule s USING (loan_id, installment_no)
     WHERE NOT s.is_cancelled AND a.p > 0 AND a.i < s.interest_part $q$);

-- T8: closed / foreclosed loans have collected their full principal
CALL assert_zero('T08 closed loans fully repaid',
 $q$ SELECT COUNT(*) FROM loans l
     JOIN (SELECT loan_id, SUM(to_principal) pp FROM payment_allocations GROUP BY 1) a USING (loan_id)
     WHERE l.status IN ('CLOSED','FORECLOSED') AND a.pp <> l.principal $q$);

-- T9: snapshot POS ties back to allocations
CALL assert_zero('T09 POS reconciliation at reporting date',
 $q$ SELECT COUNT(*) FROM v_current_book cb
     JOIN (SELECT loan_id, SUM(to_principal) pp FROM payment_allocations
           WHERE allocated_on <= fn_as_of() GROUP BY 1) a USING (loan_id)
     WHERE cb.pos <> cb.principal - a.pp $q$);

-- T10: RBI rules - DPD > 90 must be NPA; NPA must have DPD > 0 and an NPA date
CALL assert_zero('T10 DPD>90 is always NPA',
 $q$ SELECT COUNT(*) FROM loan_month_end WHERE dpd > 90 AND asset_classification < 'SUBSTANDARD' $q$);
CALL assert_zero('T11 NPA rows have DPD>0 and npa_since',
 $q$ SELECT COUNT(*) FROM loan_month_end
     WHERE asset_classification >= 'SUBSTANDARD' AND (dpd = 0 OR npa_since IS NULL) $q$);

-- T12: approved applications all disbursed; rejected never disbursed
CALL assert_zero('T12 origination consistency',
 $q$ SELECT COUNT(*) FROM loan_applications a LEFT JOIN loans l USING (application_id)
     WHERE (a.status = 'APPROVED') <> (l.loan_id IS NOT NULL) $q$);

-- T13: deterministic generator - re-running fn_rand gives same value
CALL assert_zero('T13 deterministic RNG',
 $q$ SELECT (fn_rand('abc') <> fn_rand('abc'))::int $q$);

DROP PROCEDURE assert_zero(TEXT, TEXT);
