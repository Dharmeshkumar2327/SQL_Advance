-- =====================================================================
-- 02_core_functions.sql  |  EMI maths, underwriting rules, amortisation
-- =====================================================================
SET search_path TO lending;

-- ---------------------------------------------------------------------
-- Deterministic pseudo-random number in [0,1) from any text key.
-- Using md5 instead of random() makes the whole dataset reproducible
-- regardless of row order or parallel plans.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rand(p_key TEXT)
RETURNS NUMERIC
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT ('x' || substr(md5(p_key), 1, 8))::bit(32)::bigint / 4294967296.0::numeric
$$;

-- ---------------------------------------------------------------------
-- Reporting date of the engine ("today" for the bank)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_as_of()
RETURNS DATE LANGUAGE sql IMMUTABLE AS $$ SELECT DATE '2026-11-30' $$;

-- ---------------------------------------------------------------------
-- EMI = P * r * (1+r)^n / ((1+r)^n - 1),  r = monthly rate
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_emi(p_principal NUMERIC, p_annual_rate NUMERIC, p_tenure_m INT)
RETURNS NUMERIC
LANGUAGE plpgsql IMMUTABLE STRICT AS $$
DECLARE
    r NUMERIC := p_annual_rate / 1200.0;
BEGIN
    IF p_principal <= 0 OR p_tenure_m <= 0 THEN
        RAISE EXCEPTION 'Principal and tenure must be positive (got %, %)', p_principal, p_tenure_m;
    END IF;
    IF r = 0 THEN
        RETURN round(p_principal / p_tenure_m, 2);
    END IF;
    RETURN round(p_principal * r * power(1 + r, p_tenure_m) / (power(1 + r, p_tenure_m) - 1), 2);
END $$;

-- ---------------------------------------------------------------------
-- Risk-based pricing: spread over product base rate by CIBIL band
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_risk_spread(p_cibil INT)
RETURNS NUMERIC
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
             WHEN p_cibil >= 800 THEN 0.00
             WHEN p_cibil >= 750 THEN 0.75
             WHEN p_cibil >= 725 THEN 1.50
             WHEN p_cibil >= 700 THEN 2.50
             ELSE 4.00
           END
$$;

-- ---------------------------------------------------------------------
-- Underwriting decision for one application.
-- Rules (checked in order, first failure wins):
--   R1 CIBIL >= 680
--   R2 amount & tenure within product limits
--   R3 LTV <= product max (secured only)
--   R4 FOIR (existing EMI + new EMI) / income <= 55% (60% if CIBIL >= 780)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_decide_application(p_application_id INT)
RETURNS TABLE (decision app_status, reason TEXT, rate NUMERIC, foir NUMERIC)
LANGUAGE plpgsql STABLE AS $$
DECLARE
    a  loan_applications%ROWTYPE;
    c  customers%ROWTYPE;
    p  loan_products%ROWTYPE;
    v_rate NUMERIC;
    v_emi  NUMERIC;
    v_foir NUMERIC;
    v_cap  NUMERIC;
BEGIN
    SELECT * INTO a FROM loan_applications WHERE application_id = p_application_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Application % not found', p_application_id;
    END IF;
    SELECT * INTO c FROM customers     WHERE customer_id  = a.customer_id;
    SELECT * INTO p FROM loan_products WHERE product_code = a.product_code;

    v_rate := p.base_rate + fn_risk_spread(c.cibil_score);
    v_emi  := fn_emi(a.requested_amount, v_rate, a.requested_tenure_m);
    v_foir := round((a.existing_emi + v_emi) / c.monthly_income * 100, 2);
    v_cap  := CASE WHEN c.cibil_score >= 780 THEN 60 ELSE 55 END;

    IF c.cibil_score < 680 THEN
        RETURN QUERY SELECT 'REJECTED'::app_status, 'R1: CIBIL below 680', NULL::numeric, v_foir;
    ELSIF a.requested_amount NOT BETWEEN p.min_amount AND p.max_amount
       OR a.requested_tenure_m NOT BETWEEN p.min_tenure_m AND p.max_tenure_m THEN
        RETURN QUERY SELECT 'REJECTED'::app_status, 'R2: Outside product limits', NULL::numeric, v_foir;
    ELSIF p.is_secured AND (a.collateral_value IS NULL
                            OR a.requested_amount / a.collateral_value * 100 > p.max_ltv_pct) THEN
        RETURN QUERY SELECT 'REJECTED'::app_status, 'R3: LTV above product cap', NULL::numeric, v_foir;
    ELSIF v_foir > v_cap THEN
        RETURN QUERY SELECT 'REJECTED'::app_status, format('R4: FOIR %s%% > %s%%', v_foir, v_cap), NULL::numeric, v_foir;
    ELSE
        RETURN QUERY SELECT 'APPROVED'::app_status, 'All rules passed', v_rate, v_foir;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- Amortisation schedule with a RECURSIVE CTE (reducing balance).
-- Last instalment absorbs rounding so closing balance is exactly 0.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_amortisation(
        p_principal NUMERIC, p_annual_rate NUMERIC, p_tenure_m INT, p_first_due DATE)
RETURNS TABLE (installment_no INT, due_date DATE, opening_balance NUMERIC,
               emi_amount NUMERIC, interest_part NUMERIC, principal_part NUMERIC,
               closing_balance NUMERIC)
LANGUAGE sql STABLE AS $$
WITH RECURSIVE
params AS (
    SELECT p_annual_rate / 1200.0 AS r,
           fn_emi(p_principal, p_annual_rate, p_tenure_m) AS emi
),
sched AS (
    -- anchor: instalment 1
    SELECT 1                                         AS n,
           p_principal::numeric                      AS opening,
           round(p_principal * r, 2)                 AS interest,
           CASE WHEN p_tenure_m = 1 THEN p_principal
                ELSE emi - round(p_principal * r, 2) END AS principal
    FROM params
    UNION ALL
    -- recursive step
    SELECT s.n + 1,
           s.opening - s.principal,
           round((s.opening - s.principal) * pr.r, 2),
           CASE WHEN s.n + 1 = p_tenure_m
                THEN s.opening - s.principal                        -- final: clear the balance
                ELSE pr.emi - round((s.opening - s.principal) * pr.r, 2)
           END
    FROM sched s CROSS JOIN params pr
    WHERE s.n < p_tenure_m
)
SELECT n,
       (p_first_due + (n - 1) * INTERVAL '1 month')::date,
       opening,
       interest + principal,
       interest,
       principal,
       opening - principal
FROM sched
ORDER BY n
$$;

-- ---------------------------------------------------------------------
-- Disburse an approved application: create loan + schedule atomically.
-- First EMI = 5th of the month after disbursal.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_disburse_loan(p_application_id INT, p_loan_id INT, p_disbursed_on DATE)
LANGUAGE plpgsql AS $$
DECLARE
    a  loan_applications%ROWTYPE;
    p  loan_products%ROWTYPE;
    v_first DATE := (date_trunc('month', p_disbursed_on) + INTERVAL '1 month 4 days')::date;
BEGIN
    SELECT * INTO a FROM loan_applications WHERE application_id = p_application_id FOR UPDATE;
    IF a.status <> 'APPROVED' THEN
        RAISE EXCEPTION 'Application % is %, cannot disburse', p_application_id, a.status;
    END IF;
    SELECT * INTO p FROM loan_products WHERE product_code = a.product_code;

    INSERT INTO loans (loan_id, application_id, customer_id, product_code, branch_id, officer_id,
                       principal, annual_rate, tenure_m, emi_amount, processing_fee,
                       disbursed_on, first_emi_on)
    VALUES (p_loan_id, a.application_id, a.customer_id, a.product_code, a.branch_id, a.officer_id,
            a.requested_amount, a.offered_rate, a.requested_tenure_m,
            fn_emi(a.requested_amount, a.offered_rate, a.requested_tenure_m),
            round(a.requested_amount * p.processing_fee_pct / 100, 2),
            p_disbursed_on, v_first);

    INSERT INTO emi_schedule (loan_id, installment_no, due_date, opening_balance,
                              emi_amount, interest_part, principal_part, closing_balance)
    SELECT p_loan_id, s.*
    FROM fn_amortisation(a.requested_amount, a.offered_rate, a.requested_tenure_m, v_first) s;
END $$;
