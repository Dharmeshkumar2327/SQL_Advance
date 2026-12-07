# Data dictionary

Generated from the PostgreSQL catalog (schema `lending`).

## branches

| Column | Type | Nullable |
|---|---|---|
| `branch_id` | smallint | NO |
| `branch_name` | text | NO |
| `city` | text | NO |
| `state` | text | NO |
| `region` | text | NO |

## collection_actions

| Column | Type | Nullable |
|---|---|---|
| `action_id` | bigint | NO |
| `loan_id` | integer | NO |
| `action_date` | date | NO |
| `dpd_at_action` | integer | NO |
| `action_type` | text | NO |
| `agent_id` | smallint | NO |

## collection_agents

| Column | Type | Nullable |
|---|---|---|
| `agent_id` | smallint | NO |
| `agent_name` | text | NO |
| `region` | text | NO |

## customers

| Column | Type | Nullable |
|---|---|---|
| `customer_id` | integer | NO |
| `full_name` | text | NO |
| `dob` | date | NO |
| `gender` | character | YES |
| `city` | text | NO |
| `employment` | text | NO |
| `monthly_income` | money_inr | NO |
| `cibil_score` | cibil | NO |
| `pan_masked` | text | NO |
| `behaviour` | text | NO |

## emi_schedule

| Column | Type | Nullable |
|---|---|---|
| `loan_id` | integer | NO |
| `installment_no` | smallint | NO |
| `due_date` | date | NO |
| `opening_balance` | money_inr | NO |
| `emi_amount` | money_inr | NO |
| `interest_part` | money_inr | NO |
| `principal_part` | money_inr | NO |
| `closing_balance` | money_inr | NO |
| `is_cancelled` | boolean | NO |

## installment_settlement

| Column | Type | Nullable |
|---|---|---|
| `loan_id` | integer | NO |
| `installment_no` | smallint | NO |
| `amount_paid` | money_inr | NO |
| `paid_off_on` | date | YES |

## loan_applications

| Column | Type | Nullable |
|---|---|---|
| `application_id` | integer | NO |
| `customer_id` | integer | NO |
| `product_code` | text | NO |
| `branch_id` | smallint | NO |
| `officer_id` | smallint | NO |
| `applied_on` | date | NO |
| `requested_amount` | money_inr | NO |
| `requested_tenure_m` | smallint | NO |
| `existing_emi` | money_inr | NO |
| `collateral_value` | money_inr | YES |
| `status` | app_status | NO |
| `decision_reason` | text | YES |
| `offered_rate` | pct_rate | YES |
| `decided_on` | date | YES |

## loan_month_end

| Column | Type | Nullable |
|---|---|---|
| `month_end` | date | NO |
| `loan_id` | integer | NO |
| `pos` | money_inr | NO |
| `overdue_principal` | money_inr | NO |
| `overdue_interest` | money_inr | NO |
| `installments_overdue` | smallint | NO |
| `dpd` | integer | NO |
| `dpd_bucket` | text | NO |
| `asset_classification` | asset_class | NO |
| `npa_since` | date | YES |
| `provision_pct` | numeric | NO |
| `provision_amount` | money_inr | NO |
| `mob` | smallint | NO |

## loan_officers

| Column | Type | Nullable |
|---|---|---|
| `officer_id` | smallint | NO |
| `officer_name` | text | NO |
| `branch_id` | smallint | NO |
| `joined_on` | date | NO |

## loan_products

| Column | Type | Nullable |
|---|---|---|
| `product_code` | text | NO |
| `product_name` | text | NO |
| `is_secured` | boolean | NO |
| `base_rate` | pct_rate | NO |
| `min_amount` | money_inr | NO |
| `max_amount` | money_inr | NO |
| `min_tenure_m` | smallint | NO |
| `max_tenure_m` | smallint | NO |
| `max_ltv_pct` | numeric | YES |
| `processing_fee_pct` | numeric | NO |

## loans

| Column | Type | Nullable |
|---|---|---|
| `loan_id` | integer | NO |
| `application_id` | integer | NO |
| `customer_id` | integer | NO |
| `product_code` | text | NO |
| `branch_id` | smallint | NO |
| `officer_id` | smallint | NO |
| `principal` | money_inr | NO |
| `annual_rate` | pct_rate | NO |
| `tenure_m` | smallint | NO |
| `emi_amount` | money_inr | NO |
| `processing_fee` | money_inr | NO |
| `disbursed_on` | date | NO |
| `first_emi_on` | date | NO |
| `status` | loan_status | NO |
| `closed_on` | date | YES |

## nach_presentations

| Column | Type | Nullable |
|---|---|---|
| `loan_id` | integer | NO |
| `installment_no` | smallint | NO |
| `presented_on` | date | NO |
| `status` | nach_status | NO |
| `bounce_reason` | text | YES |

## payment_allocations

| Column | Type | Nullable |
|---|---|---|
| `payment_id` | bigint | NO |
| `loan_id` | integer | NO |
| `installment_no` | smallint | NO |
| `allocated_on` | date | NO |
| `to_interest` | money_inr | NO |
| `to_principal` | money_inr | NO |

## payments

| Column | Type | Nullable |
|---|---|---|
| `payment_id` | bigint | NO |
| `loan_id` | integer | NO |
| `paid_on` | date | NO |
| `amount` | money_inr | NO |
| `ptype` | payment_type | NO |
| `mode` | payment_mode | NO |
| `utr_ref` | text | NO |
