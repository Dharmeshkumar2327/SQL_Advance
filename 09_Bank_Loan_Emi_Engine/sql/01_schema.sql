-- =====================================================================
-- Bank Loan & EMI Engine  |  01_schema.sql
-- Author : Dharmesh Kumar
-- Target : PostgreSQL 14+
-- Purpose: Core lending data model for an Indian retail-lending NBFC/bank
-- =====================================================================

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS lending CASCADE;
CREATE SCHEMA lending;
SET search_path TO lending;

-- ---------- Enumerated types ----------
CREATE TYPE app_status      AS ENUM ('PENDING','APPROVED','REJECTED');
CREATE TYPE loan_status     AS ENUM ('ACTIVE','CLOSED','FORECLOSED','WRITTEN_OFF');
CREATE TYPE payment_type    AS ENUM ('EMI','FORECLOSURE');
CREATE TYPE payment_mode    AS ENUM ('NACH','UPI','NEFT','CASH','CHEQUE');
CREATE TYPE nach_status     AS ENUM ('SUCCESS','BOUNCED');
CREATE TYPE asset_class     AS ENUM ('STANDARD','SMA-0','SMA-1','SMA-2',
                                     'SUBSTANDARD','DOUBTFUL-1','DOUBTFUL-2','DOUBTFUL-3','LOSS');

-- ---------- Domains (re-usable validated types) ----------
CREATE DOMAIN money_inr  AS NUMERIC(14,2) CHECK (VALUE >= 0);
CREATE DOMAIN pct_rate   AS NUMERIC(6,3)  CHECK (VALUE >= 0 AND VALUE <= 60);
CREATE DOMAIN cibil      AS SMALLINT      CHECK (VALUE BETWEEN 300 AND 900);

-- ---------- Master data ----------
CREATE TABLE branches (
    branch_id      SMALLINT PRIMARY KEY,
    branch_name    TEXT     NOT NULL UNIQUE,
    city           TEXT     NOT NULL,
    state          TEXT     NOT NULL,
    region         TEXT     NOT NULL CHECK (region IN ('NORTH','SOUTH','EAST','WEST'))
);

CREATE TABLE loan_officers (
    officer_id     SMALLINT PRIMARY KEY,
    officer_name   TEXT     NOT NULL,
    branch_id      SMALLINT NOT NULL REFERENCES branches,
    joined_on      DATE     NOT NULL
);

CREATE TABLE loan_products (
    product_code   TEXT PRIMARY KEY,
    product_name   TEXT      NOT NULL,
    is_secured     BOOLEAN   NOT NULL,
    base_rate      pct_rate  NOT NULL,            -- annual %, before risk spread
    min_amount     money_inr NOT NULL,
    max_amount     money_inr NOT NULL,
    min_tenure_m   SMALLINT  NOT NULL,
    max_tenure_m   SMALLINT  NOT NULL,
    max_ltv_pct    NUMERIC(5,2),                  -- only for secured products
    processing_fee_pct NUMERIC(4,2) NOT NULL,
    CHECK (max_amount > min_amount),
    CHECK (max_tenure_m >= min_tenure_m),
    CHECK ((is_secured AND max_ltv_pct IS NOT NULL) OR (NOT is_secured AND max_ltv_pct IS NULL))
);

CREATE TABLE customers (
    customer_id    INT PRIMARY KEY,
    full_name      TEXT      NOT NULL,
    dob            DATE      NOT NULL,
    gender         CHAR(1)   CHECK (gender IN ('M','F','O')),
    city           TEXT      NOT NULL,
    employment     TEXT      NOT NULL CHECK (employment IN ('SALARIED','SELF_EMPLOYED','BUSINESS')),
    monthly_income money_inr NOT NULL,
    cibil_score    cibil     NOT NULL,
    pan_masked     TEXT      NOT NULL UNIQUE CHECK (pan_masked ~ '^[A-Z]{5}X{4}[A-Z]$'),
    -- synthetic "true" repayment behaviour - used ONLY by the seed generator
    behaviour      TEXT      NOT NULL CHECK (behaviour IN ('REGULAR','LATE','STRESSED','DEFAULTER','PREPAY'))
);

-- ---------- Origination ----------
CREATE TABLE loan_applications (
    application_id     INT PRIMARY KEY,
    customer_id        INT       NOT NULL REFERENCES customers,
    product_code       TEXT      NOT NULL REFERENCES loan_products,
    branch_id          SMALLINT  NOT NULL REFERENCES branches,
    officer_id         SMALLINT  NOT NULL REFERENCES loan_officers,
    applied_on         DATE      NOT NULL,
    requested_amount   money_inr NOT NULL,
    requested_tenure_m SMALLINT  NOT NULL,
    existing_emi       money_inr NOT NULL DEFAULT 0,   -- obligations from other lenders
    collateral_value   money_inr,                      -- secured products only
    status             app_status NOT NULL DEFAULT 'PENDING',
    decision_reason    TEXT,
    offered_rate       pct_rate,
    decided_on         DATE
);

CREATE TABLE loans (
    loan_id          INT PRIMARY KEY,
    application_id   INT       NOT NULL UNIQUE REFERENCES loan_applications,
    customer_id      INT       NOT NULL REFERENCES customers,
    product_code     TEXT      NOT NULL REFERENCES loan_products,
    branch_id        SMALLINT  NOT NULL REFERENCES branches,
    officer_id       SMALLINT  NOT NULL REFERENCES loan_officers,
    principal        money_inr NOT NULL CHECK (principal > 0),
    annual_rate      pct_rate  NOT NULL,
    tenure_m         SMALLINT  NOT NULL CHECK (tenure_m BETWEEN 3 AND 360),
    emi_amount       money_inr NOT NULL,
    processing_fee   money_inr NOT NULL,
    disbursed_on     DATE      NOT NULL,
    first_emi_on     DATE      NOT NULL,
    status           loan_status NOT NULL DEFAULT 'ACTIVE',
    closed_on        DATE,
    CHECK (first_emi_on > disbursed_on),
    CHECK ((status = 'ACTIVE') = (closed_on IS NULL))
);

-- ---------- Servicing ----------
CREATE TABLE emi_schedule (
    loan_id          INT       NOT NULL REFERENCES loans ON DELETE CASCADE,
    installment_no   SMALLINT  NOT NULL,
    due_date         DATE      NOT NULL,
    opening_balance  money_inr NOT NULL,
    emi_amount       money_inr NOT NULL,
    interest_part    money_inr NOT NULL,
    principal_part   money_inr NOT NULL,
    closing_balance  money_inr NOT NULL,
    is_cancelled     BOOLEAN   NOT NULL DEFAULT FALSE,   -- TRUE after foreclosure
    PRIMARY KEY (loan_id, installment_no),
    CHECK (emi_amount = interest_part + principal_part)
);

CREATE TABLE nach_presentations (
    loan_id          INT      NOT NULL,
    installment_no   SMALLINT NOT NULL,
    presented_on     DATE     NOT NULL,
    status           nach_status NOT NULL,
    bounce_reason    TEXT,
    PRIMARY KEY (loan_id, installment_no),
    FOREIGN KEY (loan_id, installment_no) REFERENCES emi_schedule,
    CHECK ((status = 'BOUNCED') = (bounce_reason IS NOT NULL))
);

CREATE TABLE payments (
    payment_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id          INT       NOT NULL REFERENCES loans,
    paid_on          DATE      NOT NULL,
    amount           money_inr NOT NULL CHECK (amount > 0),
    ptype            payment_type NOT NULL DEFAULT 'EMI',
    mode             payment_mode NOT NULL,
    utr_ref          TEXT      NOT NULL UNIQUE
);

-- Output of the FIFO allocation engine (04_allocation_engine.sql)
CREATE TABLE payment_allocations (
    payment_id       BIGINT    NOT NULL REFERENCES payments,
    loan_id          INT       NOT NULL,
    installment_no   SMALLINT  NOT NULL,
    allocated_on     DATE      NOT NULL,
    to_interest      money_inr NOT NULL,
    to_principal     money_inr NOT NULL,
    PRIMARY KEY (payment_id, installment_no),
    FOREIGN KEY (loan_id, installment_no) REFERENCES emi_schedule
);

-- One row per instalment: how much is paid and when it was fully settled
CREATE TABLE installment_settlement (
    loan_id          INT       NOT NULL,
    installment_no   SMALLINT  NOT NULL,
    amount_paid      money_inr NOT NULL,
    paid_off_on      DATE,                       -- NULL = not yet fully paid
    PRIMARY KEY (loan_id, installment_no),
    FOREIGN KEY (loan_id, installment_no) REFERENCES emi_schedule
);

-- Month-end portfolio snapshot (05_snapshot_engine.sql)
CREATE TABLE loan_month_end (
    month_end            DATE      NOT NULL,
    loan_id              INT       NOT NULL REFERENCES loans,
    pos                  money_inr NOT NULL,     -- principal outstanding
    overdue_principal    money_inr NOT NULL,
    overdue_interest     money_inr NOT NULL,
    installments_overdue SMALLINT  NOT NULL,
    dpd                  INT       NOT NULL,
    dpd_bucket           TEXT      NOT NULL,
    asset_classification asset_class NOT NULL,
    npa_since            DATE,
    provision_pct        NUMERIC(5,2) NOT NULL,
    provision_amount     money_inr NOT NULL,
    mob                  SMALLINT  NOT NULL,     -- months on book
    PRIMARY KEY (month_end, loan_id)
);

-- Collections (06_collections.sql)
CREATE TABLE collection_agents (
    agent_id    SMALLINT PRIMARY KEY,
    agent_name  TEXT NOT NULL,
    region      TEXT NOT NULL
);

CREATE TABLE collection_actions (
    action_id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id      INT      NOT NULL REFERENCES loans,
    action_date  DATE     NOT NULL,
    dpd_at_action INT     NOT NULL,
    action_type  TEXT     NOT NULL CHECK (action_type IN
                 ('SMS_REMINDER','TELE_CALL','FIELD_VISIT','DEMAND_NOTICE','LEGAL_NOTICE','SARFAESI_13_2')),
    agent_id     SMALLINT NOT NULL REFERENCES collection_agents,
    UNIQUE (loan_id, action_date)
);

-- ---------- Indexes for the analytics workload ----------
CREATE INDEX ix_app_customer      ON loan_applications (customer_id);
CREATE INDEX ix_loans_customer    ON loans (customer_id);
CREATE INDEX ix_loans_disbursed   ON loans (disbursed_on);
CREATE INDEX ix_sched_due         ON emi_schedule (due_date) WHERE NOT is_cancelled;
CREATE INDEX ix_pay_loan_date     ON payments (loan_id, paid_on);
CREATE INDEX ix_alloc_loan        ON payment_allocations (loan_id, installment_no, allocated_on);
CREATE INDEX ix_me_loan           ON loan_month_end (loan_id, month_end);
CREATE INDEX ix_me_class          ON loan_month_end (month_end, asset_classification);

COMMENT ON TABLE loan_month_end IS 'One row per active loan per calendar month-end: POS, DPD, RBI IRACP asset class and provision.';
COMMENT ON COLUMN customers.behaviour IS 'Hidden ground-truth label used only to simulate repayments. Never use as a model feature.';
