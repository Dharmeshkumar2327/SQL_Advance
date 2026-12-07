# 🏦 Bank Loan & EMI Engine — Advanced SQL (PostgreSQL)

A complete **retail-lending core** built in pure SQL: loan origination with a rule-based underwriting engine, EMI amortisation, NACH auto-debit simulation, **set-based FIFO payment allocation**, month-end **DPD / RBI asset classification (SMA → NPA → Doubtful)** with NPA "stickiness", provisioning, collections, and 14 analytics queries of the kind a credit-risk or collections team runs every month.

> No Python, no ETL tool. Every number, from the EMI to the provision walk, is computed in PostgreSQL.

**Author:** Dharmesh Kumar · [GitHub](https://github.com/Dharmeshkumar2327) · [LinkedIn](https://www.linkedin.com/in/dharmesh-kumar-293a89235)

---

## Why this project

Indian banks and NBFCs live and die by four numbers: **disbursement growth, collection efficiency, GNPA %, and provisions**. This repo rebuilds the data engine behind those numbers from scratch, including the parts that are hard to do in SQL:

| Hard problem | How it is solved here |
|---|---|
| Building an amortisation schedule | `WITH RECURSIVE` reducing-balance schedule; last EMI absorbs rounding so the balance closes at exactly ₹0 |
| Applying partial, late and advance payments to the oldest dues first | **Interval-overlap FIFO**: cumulative dues vs cumulative cash on two number lines, joined on overlap. No cursors. |
| Interest-first appropriation inside each EMI | Overlap offsets split against the instalment's interest portion |
| DPD "as of" any past date | Instalment settlement dates + month-end grid via `generate_series` |
| RBI rule: an NPA is upgraded only when **all** arrears are cleared | Gaps-and-islands: a new "spell" starts each time DPD returns to 0; NPA date is the running `MIN` inside the spell |
| Reproducible synthetic data | `fn_rand(key)` = md5-hash-based RNG, so the same numbers come out on every machine |

---

## Headline results (reporting date 30-Nov-2026)

| Metric | Value |
|---|---|
| Live loans / AUM | 1,321 loans · **₹58.77 Cr** |
| Weighted-average lending rate | 11.22 % |
| **GNPA / NNPA** | **1.85 % / 1.30 %** |
| Provision coverage (NPA) | 30.0 % |
| PAR 30 | 3.33 % |
| Current-month collection efficiency | 91.8 % |
| Accounts with a NACH bounce in the prior quarter | **5×** more likely to be 30+ DPD three months later (2.65 % vs 0.51 %) |

Full outputs of every query: [`docs/sample_outputs.md`](docs/sample_outputs.md)

---

## Data model

```mermaid
erDiagram
    branches ||--o{ loan_officers : employs
    branches ||--o{ loan_applications : receives
    customers ||--o{ loan_applications : submits
    loan_products ||--o{ loan_applications : "applied for"
    loan_applications ||--o| loans : "approved into"
    loans ||--|{ emi_schedule : "amortises into"
    emi_schedule ||--o| nach_presentations : "auto-debit"
    loans ||--o{ payments : receives
    payments ||--|{ payment_allocations : "split by FIFO"
    emi_schedule ||--o{ payment_allocations : "settled by"
    emi_schedule ||--|| installment_settlement : status
    loans ||--o{ loan_month_end : "monthly snapshot"
    loans ||--o{ collection_actions : "chased by"
    collection_agents ||--o{ collection_actions : performs
```

| Table | Rows | What it holds |
|---|---:|---|
| `customers` | 2,000 | CIBIL score, income, employment, masked PAN |
| `loan_applications` | 2,800 | Request, existing EMIs, collateral, decision + reason |
| `loans` | 1,521 | Sanctioned terms, EMI, status (ACTIVE / CLOSED / FORECLOSED) |
| `emi_schedule` | 69,528 | Full amortisation for every loan |
| `nach_presentations` | 16,580 | Auto-debit result per due EMI, bounce reason |
| `payments` | 16,311 | EMI & foreclosure receipts (NACH, UPI, NEFT, cash, cheque) |
| `payment_allocations` | 17,754 | Output of FIFO engine: payment → instalment → interest/principal |
| `installment_settlement` | 69k | Amount paid & paid-off date per instalment |
| `loan_month_end` | 17,959 | POS, overdue, DPD, bucket, RBI class, NPA date, provision, MOB |
| `collection_actions` | 977 | SMS → tele-call → field visit → notice → SARFAESI ladder |

Data dictionary: [`docs/data_dictionary.md`](docs/data_dictionary.md)

---

## Pipeline

```
01_schema.sql              enums, domains, 14 tables, CHECK / FK constraints, indexes
02_core_functions.sql      fn_emi, fn_risk_spread, fn_decide_application, fn_amortisation, sp_disburse_loan
03_seed_data.sql           customers → applications → underwriting → disbursal → NACH & payments → foreclosures
04_allocation_engine.sql   FIFO interval-overlap allocation, settlement dates, auto-closure of repaid loans
05_snapshot_engine.sql     month-end DPD, buckets, SMA/NPA/Doubtful with stickiness, provisioning
06_collections_and_views.sql  collection ladder, v_installment_status, v_current_book, v_loan_360
tests/test_integrity.sql   13 assertions (balances, allocation, RBI rules, reconciliation)
```

### Underwriting rules (`fn_decide_application`)
1. **R1** CIBIL ≥ 680
2. **R2** Amount and tenure inside product limits
3. **R3** LTV ≤ product cap (secured products)
4. **R4** FOIR = (existing EMI + new EMI) / income ≤ 55 % (60 % if CIBIL ≥ 780)

Approved rate = product base rate + risk spread by CIBIL band (0 – 4 %).

### RBI IRACP classification (simplified retail version)
| DPD | Class | Provision |
|---|---|---|
| 0 | Standard | 0.40 % |
| 1–30 / 31–60 / 61–90 | SMA-0 / SMA-1 / SMA-2 | 0.40 % |
| > 90, NPA < 12 m | Sub-standard | 15 % (unsecured 25 %) |
| NPA 12–24 / 24–48 / > 48 m | Doubtful-1 / 2 / 3 | 25 / 40 / 100 % (unsecured 100 %) |

An account that has become NPA stays NPA (and keeps ageing) until DPD returns to **0**, even if a part payment brings DPD below 90.

---

## Analytics (`analytics/`)

| # | Query | SQL techniques |
|---|---|---|
| 01 | Portfolio overview: AUM, share, WA rate, residual tenure | `ROLLUP`, weighted averages, `FILTER` |
| 02 | Disbursement trend: MoM growth, 3-month MA, YTD | `generate_series` gap-fill, `LAG`, window frames, partitioned running sum |
| 03 | DPD bucket mix, GNPA / NNPA / PCR trend | pivot with `FILTER`, enum ordering |
| 04 | **Vintage curves** (ever 30+ DPD at MOB 3/6/9/12/18) | running `MAX` ever-flag, cohort pivot, maturity masking |
| 05 | **Roll-rate matrix** | month-on-month self join, row-percent with window `SUM` |
| 06 | Collection efficiency (current vs overall incl. arrears) | multi-CTE month grid |
| 07 | NACH bounce rate & **longest consecutive-bounce streak** | gaps-and-islands, `mode() WITHIN GROUP` |
| 08 | **Early-warning signals** + back-test | `REGR_SLOPE` on payment delays, scoring |
| 09 | Underwriting funnel & risk-adjusted yield by CIBIL band | `GROUPING SETS`, `width_bucket`, `percentile_cont` |
| 10 | Branch / officer scorecard | `RANK`, `NTILE`, `PERCENT_RANK`, `DISTINCT ON` |
| 11 | Foreclosure rate & interest income forgone | correlated subqueries |
| 12 | NPA income reversal & **provision walk** | `FULL OUTER JOIN` of two month-ends |
| 13 | Customer statement of account (passbook) | `UNION ALL` ledger, running balance |
| 14 | Collection action & agent effectiveness | next-month outcome, `DENSE_RANK` |

### Some findings
- **Vintages are worsening**: 2025-Q4 loans hit 7.3 % ever-30+ by MOB 9 vs 1.5 % for 2024-Q4 — growth came with weaker credit.
- **Roll rates**: 47 % of 31–60 DPD accounts roll to 61–90 next month, and 43 % of 61–90 roll into NPA. Once 90+, nothing cures — collections must win before day 60.
- **Pricing doesn't cover risk at the bottom**: the 680–719 CIBIL band pays the highest rate (13.2 %) but has the lowest risk-adjusted yield (~9.9 %).
- **Tele-calling cures ~63 %** of early-bucket cases; field visits after day 30 cure under 6 %.

---

## Run it

Requires PostgreSQL 14+ (tested on 16).

```bash
createdb bankloan
./run_all.sh bankloan          # builds everything in ~6 seconds and runs the tests
psql -d bankloan -f analytics/04_vintage_analysis.sql
```

Windows / pgAdmin: run the six files in `sql/` in order, then `tests/test_integrity.sql`.

Expected test output:
```
NOTICE:  PASS  T01 EMI formula
NOTICE:  PASS  T02 schedule principal = loan principal
...
NOTICE:  PASS  T13 deterministic RNG
```

Try the functions directly:
```sql
SET search_path TO lending;
SELECT fn_emi(1000000, 9.5, 60);                              -- EMI for ₹10 L @ 9.5% for 5 yrs
SELECT * FROM fn_amortisation(500000, 11.5, 12, '2026-01-05'); -- full schedule
SELECT * FROM fn_decide_application(42);                      -- why was app 42 approved/rejected?
SELECT * FROM v_loan_360 WHERE dpd > 90 ORDER BY pos DESC;
```

---

## Notes & limitations
- All data is synthetic; names, PANs and branches are generated. The `customers.behaviour` column is the generator's hidden label and must never be used as a model feature.
- Provisioning and classification follow RBI IRACP norms in simplified form (no restructuring, write-offs or ECL/Ind AS 109 staging).
- Fixed-rate loans only; floating-rate resets are a natural next extension.

## Possible extensions
- Ind AS 109 ECL staging (Stage 1/2/3) with PD × LGD × EAD
- Floating-rate resets on repo-rate changes (EMI vs tenure adjustment)
- Restructuring and one-time settlement (OTS) workflows
- Power BI / Tableau dashboard on `loan_month_end`

## License
MIT
