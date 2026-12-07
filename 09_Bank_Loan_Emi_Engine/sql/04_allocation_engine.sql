-- =====================================================================
-- 04_allocation_engine.sql  |  Set-based FIFO payment allocation
--
-- Idea: put every loan's dues on a number line (cumulative EMI) and its
-- payments on a second number line (cumulative cash). Where a payment's
-- interval overlaps an instalment's interval, that overlap is the amount
-- of that payment applied to that instalment. Oldest dues are cleared
-- first (FIFO) with no loops or cursors.
--
-- Inside an instalment the money clears INTEREST first, then PRINCIPAL
-- (the usual appropriation order used by Indian lenders).
-- =====================================================================
SET search_path TO lending;

TRUNCATE payment_allocations, installment_settlement;

-- ---------- 1. EMI payments -> instalments ----------
INSERT INTO payment_allocations (payment_id, loan_id, installment_no, allocated_on, to_interest, to_principal)
WITH dues AS (
    SELECT loan_id, installment_no, interest_part,
           SUM(emi_amount) OVER w - emi_amount AS d_lo,
           SUM(emi_amount) OVER w              AS d_hi
    FROM emi_schedule
    WHERE NOT is_cancelled
    WINDOW w AS (PARTITION BY loan_id ORDER BY installment_no)
),
cash AS (
    SELECT payment_id, loan_id, paid_on,
           SUM(amount) OVER w - amount AS p_lo,
           SUM(amount) OVER w          AS p_hi
    FROM payments
    WHERE ptype = 'EMI'
    WINDOW w AS (PARTITION BY loan_id ORDER BY paid_on, payment_id)
),
overlap AS (
    SELECT c.payment_id, d.loan_id, d.installment_no, c.paid_on, d.interest_part,
           greatest(c.p_lo, d.d_lo) - d.d_lo AS a,      -- start offset inside instalment
           least(c.p_hi, d.d_hi)    - d.d_lo AS b       -- end offset inside instalment
    FROM cash c
    JOIN dues d
      ON d.loan_id = c.loan_id
     AND c.p_lo < d.d_hi
     AND c.p_hi > d.d_lo
)
SELECT payment_id, loan_id, installment_no, paid_on,
       least(b, interest_part) - least(a, interest_part)                       AS to_interest,
       (b - a) - (least(b, interest_part) - least(a, interest_part))           AS to_principal
FROM overlap;

-- ---------- 2. Foreclosure payments -> principal of cancelled instalments ----------
INSERT INTO payment_allocations (payment_id, loan_id, installment_no, allocated_on, to_interest, to_principal)
SELECT p.payment_id, s.loan_id, s.installment_no, p.paid_on, 0, s.principal_part
FROM payments p
JOIN emi_schedule s ON s.loan_id = p.loan_id AND s.is_cancelled
WHERE p.ptype = 'FORECLOSURE';

-- ---------- 3. Settlement status per instalment ----------
-- paid_off_on = date of the allocation that brought the running total up to the EMI
INSERT INTO installment_settlement (loan_id, installment_no, amount_paid, paid_off_on)
SELECT s.loan_id, s.installment_no,
       coalesce(x.total, 0),
       x.paid_off_on
FROM emi_schedule s
LEFT JOIN LATERAL (
    SELECT SUM(to_interest + to_principal) AS total,
           MIN(allocated_on) FILTER (WHERE running >= s.emi_amount) AS paid_off_on
    FROM (
        SELECT allocated_on, to_interest + to_principal AS amt, to_interest, to_principal,
               SUM(to_interest + to_principal) OVER (ORDER BY allocated_on, payment_id) AS running
        FROM payment_allocations pa
        WHERE pa.loan_id = s.loan_id AND pa.installment_no = s.installment_no
    ) r
) x ON TRUE
WHERE NOT s.is_cancelled;

-- ---------- 4. Close loans whose every instalment is settled ----------
UPDATE loans l
SET    status = 'CLOSED',
       closed_on = z.last_paid
FROM (
    SELECT loan_id, MAX(paid_off_on) AS last_paid
    FROM installment_settlement
    GROUP BY loan_id
    HAVING bool_and(paid_off_on IS NOT NULL)
) z
WHERE l.loan_id = z.loan_id AND l.status = 'ACTIVE';

ANALYZE payment_allocations;
ANALYZE installment_settlement;
