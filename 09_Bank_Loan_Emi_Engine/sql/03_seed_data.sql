-- =====================================================================
-- 03_seed_data.sql  |  Deterministic synthetic data (fully reproducible)
-- Customers -> applications -> underwriting -> disbursal -> repayments
-- =====================================================================
SET search_path TO lending;

-- ---------- Branches ----------
INSERT INTO branches VALUES
 (1,'Bengaluru Koramangala','Bengaluru','Karnataka','SOUTH'),
 (2,'Chennai T Nagar','Chennai','Tamil Nadu','SOUTH'),
 (3,'Hyderabad Madhapur','Hyderabad','Telangana','SOUTH'),
 (4,'Mumbai Andheri','Mumbai','Maharashtra','WEST'),
 (5,'Pune Hinjewadi','Pune','Maharashtra','WEST'),
 (6,'Ahmedabad Navrangpura','Ahmedabad','Gujarat','WEST'),
 (7,'Delhi Karol Bagh','New Delhi','Delhi','NORTH'),
 (8,'Lucknow Hazratganj','Lucknow','Uttar Pradesh','NORTH'),
 (9,'Patna Boring Road','Patna','Bihar','EAST'),
 (10,'Kolkata Salt Lake','Kolkata','West Bengal','EAST');

-- ---------- Loan officers (3 per branch) ----------
INSERT INTO loan_officers
SELECT (b - 1) * 3 + o,
       (ARRAY['Aarav','Priya','Rohan','Sneha','Vikram','Ananya','Karan','Meera','Arjun','Divya'])[1 + ((b * 7 + o) % 10)]
       || ' ' ||
       (ARRAY['Sharma','Iyer','Reddy','Patel','Singh','Das','Nair','Gupta','Mehta','Kumar'])[1 + ((b * 3 + o * 5) % 10)],
       b,
       DATE '2019-01-01' + (fn_rand('off' || b || o) * 1500)::int
FROM generate_series(1, 10) b, generate_series(1, 3) o;

-- ---------- Products ----------
INSERT INTO loan_products VALUES
 ('HOME',    'Home Loan',          TRUE,   8.50, 500000, 7500000,  60, 180, 80.00, 0.50),
 ('AUTO',    'Car Loan',           TRUE,   9.25, 200000, 1500000,  12,  84, 85.00, 1.00),
 ('GOLD',    'Gold Loan',          TRUE,  10.00,  25000,  500000,   6,  24, 75.00, 0.50),
 ('PERSONAL','Personal Loan',      FALSE, 11.50,  50000, 1500000,  12,  60, NULL,  2.00),
 ('BUSINESS','MSME Business Loan', FALSE, 14.00, 200000, 3000000,  12,  60, NULL,  2.00);

-- ---------- Customers (2,000) ----------
INSERT INTO customers
SELECT id,
       (ARRAY['Aditya','Pooja','Rahul','Neha','Sanjay','Kavya','Manish','Ritu','Deepak','Swati',
              'Amit','Shalini','Nikhil','Ishita','Suresh','Lakshmi','Imran','Fatima','Gurpreet','Harleen'])
           [1 + floor(fn_rand('fn' || id) * 20)::int]
       || ' ' ||
       (ARRAY['Verma','Krishnan','Rao','Joshi','Yadav','Banerjee','Menon','Agarwal','Chauhan','Pillai',
              'Mishra','Khan','Bhat','Saxena','Ghosh','Desai','Kulkarni','Tiwari','Sinha','Gill'])
           [1 + floor(fn_rand('ln' || id) * 20)::int],
       DATE '1965-01-01' + (fn_rand('dob' || id) * 13000)::int,
       CASE WHEN fn_rand('g' || id) < 0.62 THEN 'M' WHEN fn_rand('g' || id) < 0.995 THEN 'F' ELSE 'O' END,
       (ARRAY['Bengaluru','Chennai','Hyderabad','Mumbai','Pune','Ahmedabad','New Delhi','Lucknow','Patna','Kolkata'])
           [1 + floor(fn_rand('city' || id) * 10)::int],
       emp,
       round((CASE emp WHEN 'SALARIED' THEN 25000 WHEN 'SELF_EMPLOYED' THEN 30000 ELSE 40000 END
              + power(fn_rand('inc' || id), 2) * 260000) / 500) * 500,
       score,
       chr(65 + (id % 26)) || chr(65 + (id / 26 % 26)) || chr(65 + (id / 676 % 26)) || 'P'
           || chr(65 + (id * 7 % 26)) || 'XXXX' || chr(65 + (id * 11 % 26)),
       -- hidden behaviour, correlated with bureau score
       CASE
         WHEN score >= 780 THEN CASE WHEN rb < .70 THEN 'REGULAR' WHEN rb < .82 THEN 'LATE'
                                     WHEN rb < .86 THEN 'STRESSED' WHEN rb < .88 THEN 'DEFAULTER' ELSE 'PREPAY' END
         WHEN score >= 720 THEN CASE WHEN rb < .55 THEN 'REGULAR' WHEN rb < .73 THEN 'LATE'
                                     WHEN rb < .83 THEN 'STRESSED' WHEN rb < .89 THEN 'DEFAULTER' ELSE 'PREPAY' END
         ELSE                   CASE WHEN rb < .38 THEN 'REGULAR' WHEN rb < .60 THEN 'LATE'
                                     WHEN rb < .77 THEN 'STRESSED' WHEN rb < .92 THEN 'DEFAULTER' ELSE 'PREPAY' END
       END
FROM (
    SELECT id,
           (ARRAY['SALARIED','SALARIED','SALARIED','SELF_EMPLOYED','BUSINESS'])[1 + floor(fn_rand('emp' || id) * 5)::int] AS emp,
           least(890, 560 + floor(sqrt(fn_rand('cibil' || id)) * 330))::int AS score,
           fn_rand('beh' || id) AS rb
    FROM generate_series(1, 2000) id
) c;

-- ---------- Applications (2,800) ----------
INSERT INTO loan_applications (application_id, customer_id, product_code, branch_id, officer_id,
                               applied_on, requested_amount, requested_tenure_m, existing_emi, collateral_value)
SELECT a.app_id, a.cust_id, a.prod, a.branch_id,
       (a.branch_id - 1) * 3 + 1 + floor(fn_rand('ofc' || a.app_id) * 3)::int,
       a.applied_on,
       greatest(p.min_amount,
                round((p.min_amount + power(fn_rand('amt' || a.app_id), 2.2) * (p.max_amount - p.min_amount)) / 1000) * 1000),
       CASE WHEN a.prod = 'GOLD' THEN (ARRAY[6,12,18,24])[1 + floor(fn_rand('ten' || a.app_id) * 4)::int]
            ELSE p.min_tenure_m + 12 * floor(fn_rand('ten' || a.app_id) * ((p.max_tenure_m - p.min_tenure_m) / 12 + 1))::int
       END,
       round(c.monthly_income * fn_rand('xemi' || a.app_id) * 0.30 / 100) * 100,
       CASE WHEN p.is_secured THEN
            round(greatest(p.min_amount,
                  round((p.min_amount + power(fn_rand('amt' || a.app_id), 2.2) * (p.max_amount - p.min_amount)) / 1000) * 1000)
                  / (0.45 + fn_rand('ltv' || a.app_id) * 0.50), -3)
       END
FROM (
    SELECT g AS app_id,
           1 + floor(fn_rand('cust' || g) * 2000)::int AS cust_id,
           CASE WHEN r < .12 THEN 'HOME' WHEN r < .32 THEN 'AUTO' WHEN r < .47 THEN 'GOLD'
                WHEN r < .82 THEN 'PERSONAL' ELSE 'BUSINESS' END AS prod,
           1 + floor(fn_rand('br' || g) * 10)::int AS branch_id,
           -- growth curve: more applications in later months
           DATE '2024-01-01' + floor(sqrt(fn_rand('dt' || g)) * (DATE '2026-10-15' - DATE '2024-01-01'))::int AS applied_on
    FROM (SELECT g, fn_rand('prod' || g) AS r FROM generate_series(1, 2800) g) s
) a
JOIN loan_products p ON p.product_code = a.prod
JOIN customers     c ON c.customer_id  = a.cust_id;

-- ---------- Underwriting: run the rule engine on every application ----------
UPDATE loan_applications la
SET    status          = d.decision,
       decision_reason = d.reason,
       offered_rate    = d.rate,
       decided_on      = la.applied_on + 1 + floor(fn_rand('dec' || la.application_id) * 6)::int
FROM   loan_applications x
CROSS  JOIN LATERAL fn_decide_application(x.application_id) d
WHERE  x.application_id = la.application_id;

-- ---------- Disbursal: every approved application becomes a loan ----------
DO $$
DECLARE
    r RECORD;
    v_loan_id INT := 100000;
BEGIN
    FOR r IN SELECT application_id, decided_on
             FROM loan_applications
             WHERE status = 'APPROVED'
             ORDER BY decided_on, application_id
    LOOP
        v_loan_id := v_loan_id + 1;
        CALL sp_disburse_loan(r.application_id, v_loan_id,
                              r.decided_on + 1 + floor(fn_rand('disb' || r.application_id) * 7)::int);
    END LOOP;
END $$;

-- ---------- Repayment simulation ----------
-- Each instalment due on or before the reporting date is given a regime from
-- the customer's hidden behaviour, then a NACH result, a payment delay and
-- (sometimes) a split payment.
CREATE TEMP TABLE repay_plan AS
WITH base AS (
    SELECT s.loan_id, s.installment_no AS k, s.due_date, s.emi_amount AS emi, s.closing_balance,
           l.tenure_m AS t, c.behaviour,
           fn_rand('n'  || s.loan_id || '-' || s.installment_no) AS r_nach,
           fn_rand('d'  || s.loan_id || '-' || s.installment_no) AS r_delay,
           fn_rand('p'  || s.loan_id || '-' || s.installment_no) AS r_part,
           fn_rand('m'  || s.loan_id || '-' || s.installment_no) AS r_mode,
           3 + floor(fn_rand('ss' || s.loan_id) * l.tenure_m * 0.6)::int AS stress_start,
           2 + floor(fn_rand('da' || s.loan_id) * least(l.tenure_m, 24))::int AS default_at,
           4 + floor(fn_rand('pp' || s.loan_id) * l.tenure_m * 0.7)::int AS prepay_at
    FROM emi_schedule s
    JOIN loans l     USING (loan_id)
    JOIN customers c USING (customer_id)
    WHERE s.due_date <= fn_as_of()
), regime AS (
    SELECT *,
           CASE behaviour
             WHEN 'REGULAR'   THEN 'R'
             WHEN 'LATE'      THEN 'L'
             WHEN 'STRESSED'  THEN CASE WHEN k < stress_start THEN 'R' ELSE 'S' END
             WHEN 'DEFAULTER' THEN CASE WHEN k < default_at   THEN 'L' ELSE 'D' END
             WHEN 'PREPAY'    THEN CASE WHEN prepay_at >= t   THEN 'R'
                                        WHEN k <  prepay_at   THEN 'R'
                                        WHEN k =  prepay_at   THEN 'F'
                                        ELSE 'X' END       -- after foreclosure
           END AS rg
    FROM base
), nach AS (
    SELECT *,
           CASE rg WHEN 'R' THEN r_nach < .95 WHEN 'L' THEN r_nach < .60
                   WHEN 'S' THEN r_nach < .25 WHEN 'D' THEN FALSE WHEN 'F' THEN TRUE END AS nach_ok
    FROM regime WHERE rg <> 'X'
)
SELECT *,
       CASE WHEN nach_ok THEN 0
            ELSE CASE rg WHEN 'R' THEN 2  + floor(r_delay * 7)::int
                         WHEN 'L' THEN 3  + floor(r_delay * 43)::int
                         WHEN 'S' THEN 15 + floor(r_delay * 116)::int END
       END AS delay_days,
       (rg = 'S' AND NOT nach_ok AND r_part < .15) AS is_split
FROM nach;

INSERT INTO nach_presentations (loan_id, installment_no, presented_on, status, bounce_reason)
SELECT loan_id, k, due_date,
       CASE WHEN nach_ok THEN 'SUCCESS'::nach_status ELSE 'BOUNCED' END,
       CASE WHEN NOT nach_ok THEN
            (ARRAY['INSUFFICIENT FUNDS','INSUFFICIENT FUNDS','INSUFFICIENT FUNDS',
                   'ACCOUNT BLOCKED','MANDATE CANCELLED','PAYMENT STOPPED BY DRAWER'])
            [1 + floor(r_mode * 6)::int]
       END
FROM repay_plan;

-- Payments: first leg (full EMI, or half if split), second leg 30 days later for splits
INSERT INTO payments (loan_id, paid_on, amount, ptype, mode, utr_ref)
SELECT loan_id, paid_on, amount, 'EMI', mode,
       'UTR' || upper(substr(md5(loan_id || '-' || k || '-' || leg), 1, 14))
FROM (
    SELECT loan_id, k, 1 AS leg, due_date + delay_days AS paid_on,
           CASE WHEN is_split THEN round(emi / 2, 2) ELSE emi END AS amount,
           CASE WHEN nach_ok THEN 'NACH'::payment_mode
                WHEN r_mode < .60 THEN 'UPI' WHEN r_mode < .80 THEN 'NEFT'
                WHEN r_mode < .95 THEN 'CASH' ELSE 'CHEQUE' END AS mode
    FROM repay_plan WHERE rg <> 'D'
    UNION ALL
    SELECT loan_id, k, 2, due_date + delay_days + 30, emi - round(emi / 2, 2), 'UPI'
    FROM repay_plan WHERE is_split
) p
WHERE paid_on <= fn_as_of()
ORDER BY paid_on, loan_id, k, leg;

-- Foreclosures: pay the remaining principal on the foreclosure instalment's due date
INSERT INTO payments (loan_id, paid_on, amount, ptype, mode, utr_ref)
SELECT loan_id, due_date, closing_balance, 'FORECLOSURE', 'NEFT',
       'UTR' || upper(substr(md5('FC' || loan_id), 1, 14))
FROM repay_plan
WHERE rg = 'F'
ORDER BY due_date, loan_id;

UPDATE emi_schedule s
SET    is_cancelled = TRUE
FROM   repay_plan f
WHERE  f.rg = 'F' AND s.loan_id = f.loan_id AND s.installment_no > f.k;

UPDATE loans l
SET    status = 'FORECLOSED', closed_on = f.due_date
FROM   repay_plan f
WHERE  f.rg = 'F' AND l.loan_id = f.loan_id;

-- ---------- Collection agents ----------
INSERT INTO collection_agents VALUES
 (1,'Ravi Shetty','SOUTH'),(2,'Anita Rao','SOUTH'),(3,'Mohan Kumar','SOUTH'),
 (4,'Sachin Pawar','WEST'),(5,'Hetal Shah','WEST'),(6,'Nilesh Jadhav','WEST'),
 (7,'Rakesh Malhotra','NORTH'),(8,'Sunita Yadav','NORTH'),(9,'Ajay Chaudhary','NORTH'),
 (10,'Subhash Mondal','EAST'),(11,'Rina Sen','EAST'),(12,'Pankaj Jha','EAST');

ANALYZE;
