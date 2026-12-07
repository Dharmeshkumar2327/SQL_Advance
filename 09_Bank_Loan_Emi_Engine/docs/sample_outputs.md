# Sample outputs

Captured by running every file in `analytics/` on PostgreSQL 16 against the seeded database (reporting date **30-Nov-2026**). Because the generator is deterministic, you will get the same numbers.

## 01_portfolio_overview.sql

```text
   product   | live_loans | aum_cr | share_pct | wa_rate_pct | wa_residual_tenure_m | avg_ticket | delinquent_loans 
-------------+------------+--------+-----------+-------------+----------------------+------------+------------------
 HOME        |        127 |  19.48 |      33.1 |        9.37 |                121.1 |    1646000 |               11
 PERSONAL    |        577 |  14.90 |      25.4 |       12.24 |                 33.5 |     349406 |               46
 AUTO        |        284 |  12.66 |      21.5 |       10.06 |                 50.7 |     554391 |               21
 BUSINESS    |        206 |  10.73 |      18.3 |       14.54 |                 34.9 |     684947 |               23
 GOLD        |        127 |   1.00 |       1.7 |       11.10 |                 12.1 |     152756 |               14
 == TOTAL == |       1321 |  58.77 |     100.0 |       11.22 |                 66.1 |     551548 |              115

```

## 02_disbursement_trend.sql

```text
  mon   | loans | disbursed_lakh | mom_growth_pct | ma3_lakh | ytd_cr 
--------+-------+----------------+----------------+----------+--------
 Jan-24 |     1 |            0.7 |                |      0.7 |   0.01
 Feb-24 |     3 |           13.9 |         1802.7 |      7.3 |   0.15
 Mar-24 |     5 |           49.3 |          254.6 |     21.3 |   0.64
 Apr-24 |    10 |           51.5 |            4.5 |     38.2 |   1.15
 May-24 |     7 |           14.7 |          -71.4 |     38.5 |   1.30
 Jun-24 |    15 |          103.0 |          601.3 |     56.4 |   2.33
 Jul-24 |    14 |           51.4 |          -50.1 |     56.4 |   2.84
 Aug-24 |    26 |          160.1 |          211.4 |    104.9 |   4.45
 Sep-24 |    21 |           98.8 |          -38.3 |    103.5 |   5.43
 Oct-24 |    25 |          167.0 |           69.0 |    142.0 |   7.10
 Nov-24 |    23 |          104.5 |          -37.5 |    123.4 |   8.15
 Dec-24 |    24 |          120.4 |           15.2 |    130.6 |   9.35
 Jan-25 |    42 |          169.5 |           40.8 |    131.4 |   1.69
 Feb-25 |    32 |          183.9 |            8.5 |    157.9 |   3.53
 Mar-25 |    38 |          166.1 |           -9.7 |    173.1 |   5.19
 Apr-25 |    32 |          178.3 |            7.3 |    176.1 |   6.98
 May-25 |    37 |          186.8 |            4.8 |    177.0 |   8.84
 Jun-25 |    61 |          314.8 |           68.6 |    226.6 |  11.99
 Jul-25 |    54 |          279.3 |          -11.3 |    260.3 |  14.79
 Aug-25 |    66 |          495.1 |           77.3 |    363.1 |  19.74
 Sep-25 |    46 |          262.2 |          -47.0 |    345.5 |  22.36
 Oct-25 |    56 |          260.6 |           -0.6 |    339.3 |  24.96
 Nov-25 |    64 |          294.7 |           13.1 |    272.5 |  27.91
 Dec-25 |    66 |          364.7 |           23.7 |    306.7 |  31.56
 Jan-26 |    60 |          253.2 |          -30.6 |    304.2 |   2.53
 Feb-26 |    67 |          354.9 |           40.2 |    324.3 |   6.08
 Mar-26 |    77 |          401.7 |           13.2 |    336.6 |  10.10
 Apr-26 |    75 |          370.7 |           -7.7 |    375.8 |  13.81
 May-26 |    76 |          393.4 |            6.1 |    388.6 |  17.74
 Jun-26 |    88 |          459.9 |           16.9 |    408.0 |  22.34
 Jul-26 |    88 |          600.4 |           30.5 |    484.6 |  28.34
 Aug-26 |    78 |          371.0 |          -38.2 |    477.1 |  32.05
 Sep-26 |    84 |          350.1 |           -5.6 |    440.5 |  35.56
 Oct-26 |    60 |          261.7 |          -25.3 |    327.6 |  38.17

```

## 03_asset_quality_gnpa.sql

```text
 product  | Current | 1-30  | 31-60 | 61-90 |  90+  | PAR30 % 
----------+---------+-------+-------+-------+-------+---------
 AUTO     |  1170.9 |  59.7 |   7.3 |   3.3 |  25.2 |    2.83
 BUSINESS |   973.0 |  50.9 |  13.1 |       |  35.6 |    4.54
 GOLD     |    93.7 |   2.1 |   1.1 |   0.5 |   2.8 |    4.37
 HOME     |  1818.4 |  92.6 |   4.8 |  15.4 |  16.6 |    1.89
 PERSONAL |  1379.4 |  40.4 |  41.4 |   0.5 |  28.3 |    4.71
 TOTAL    |  5435.3 | 245.6 |  67.6 |  19.6 | 108.5 |    3.33

 month_end  | book_cr | gnpa_pct | nnpa_pct | pcr_pct | total_provision_lakh 
------------+---------+----------+----------+---------+----------------------
 2025-12-31 |   34.41 |     0.43 |     0.33 |    23.8 |                 17.3
 2026-01-31 |   35.91 |     0.49 |     0.37 |    24.0 |                 18.5
 2026-02-28 |   38.32 |     0.53 |     0.41 |    24.2 |                 20.2
 2026-03-31 |   41.27 |     0.50 |     0.38 |    24.2 |                 21.4
 2026-04-30 |   43.81 |     0.57 |     0.43 |    24.3 |                 23.5
 2026-05-31 |   46.70 |     0.77 |     0.58 |    24.5 |                 27.3
 2026-06-30 |   50.19 |     0.88 |     0.68 |    23.1 |                 30.1
 2026-07-31 |   54.97 |     0.81 |     0.62 |    24.0 |                 32.5
 2026-08-31 |   57.14 |     1.46 |     1.16 |    21.0 |                 40.1
 2026-09-30 |   59.20 |     1.44 |     1.14 |    20.9 |                 41.2
 2026-10-31 |   60.27 |     1.66 |     1.16 |    30.2 |                 53.9
 2026-11-30 |   58.77 |     1.85 |     1.30 |    30.0 |                 55.6

```

## 04_vintage_analysis.sql

```text
 vintage | loans | disbursed_cr | MOB3 | MOB6 | MOB9 | MOB12 | MOB18 
---------+-------+--------------+------+------+------+-------+-------
 2024-Q1 |     9 |         0.64 | 0.00 | 0.00 | 0.00 |  0.00 |  6.00
 2024-Q2 |    32 |         1.69 | 0.00 | 0.50 | 0.50 |  0.50 |  0.50
 2024-Q3 |    61 |         3.10 | 0.00 | 0.00 | 1.89 |  6.64 |  8.06
 2024-Q4 |    72 |         3.92 | 0.00 | 1.54 | 1.54 |  5.11 |  5.79
 2025-Q1 |   112 |         5.19 | 0.00 | 0.11 | 2.50 |  2.71 |  5.42
 2025-Q2 |   130 |         6.80 | 0.00 | 1.67 | 3.22 |  3.70 |  3.51
 2025-Q3 |   166 |        10.37 | 0.00 | 3.03 | 3.03 |  4.90 |      
 2025-Q4 |   186 |         9.20 | 0.00 | 4.46 | 7.29 |  5.62 |      
 2026-Q1 |   204 |        10.10 | 0.05 | 0.28 | 0.81 |       |      
 2026-Q2 |   239 |        12.24 | 0.62 | 0.51 |      |       |      
 2026-Q3 |   250 |        13.22 | 1.82 |      |      |       |      
 2026-Q4 |    60 |         2.62 |      |      |      |       |      

```

## 05_roll_rate_matrix.sql

```text
 from_bucket | accounts | →Current | →1-30 | →31-60 | →61-90 | →90+  | →Closed 
-------------+----------+----------+-------+--------+--------+-------+---------
 0 Current   |     6622 |     95.1 |   3.5 |        |        |       |     1.4
 1-30        |      304 |     56.9 |  25.7 |   16.1 |        |       |     1.3
 31-60       |       70 |      4.3 |  17.1 |   30.0 |   47.1 |       |     1.4
 61-90       |       44 |      2.3 |   4.5 |   15.9 |   29.5 |  43.2 |     4.5
 91-180      |       45 |          |       |        |        | 100.0 |        
 181-365     |       38 |          |       |        |        | 100.0 |        
 365+        |       25 |          |       |        |        | 100.0 |        

```

## 06_collection_efficiency.sql

```text
  mon   | demand_lakh | opening_arrears_lakh | current_ce_pct | overall_ce_pct 
--------+-------------+----------------------+----------------+----------------
 Jun-24 |         4.6 |                  0.0 |         100.00 |         100.00
 Jul-24 |         6.9 |                  0.0 |         100.00 |         100.00
 Aug-24 |         8.7 |                  0.0 |          99.73 |          99.73
 Sep-24 |        12.5 |                  0.0 |          98.85 |          98.85
 Oct-24 |        15.7 |                  0.1 |          98.27 |          97.81
 Nov-24 |        21.2 |                  0.3 |          99.65 |          99.65
 Dec-24 |        25.0 |                  0.1 |          98.61 |          98.32
 Jan-25 |        28.8 |                  0.4 |          96.60 |          96.65
 Feb-25 |        34.5 |                  1.0 |          95.00 |          94.93
 Mar-25 |        39.4 |                  1.8 |          98.98 |          99.03
 Apr-25 |        44.2 |                  0.4 |          95.53 |          95.57
 May-25 |        47.0 |                  2.0 |          95.77 |          95.10
 Jun-25 |        53.1 |                  2.4 |          93.66 |          91.79
 Jul-25 |        63.5 |                  4.6 |          94.62 |          93.77
 Aug-25 |        70.9 |                  4.2 |          94.19 |          91.35
 Sep-25 |        82.4 |                  6.5 |          93.95 |          90.83
 Oct-25 |        90.5 |                  8.1 |          92.83 |          88.64
 Nov-25 |        98.2 |                 11.2 |          94.38 |          89.04
 Dec-25 |       106.5 |                 12.0 |          91.73 |          86.31
 Jan-26 |       115.8 |                 16.2 |          94.61 |          89.27
 Feb-26 |       121.1 |                 14.2 |          93.91 |          86.95
 Mar-26 |       131.5 |                 17.7 |          93.16 |          86.81
 Apr-26 |       140.9 |                 19.7 |          94.64 |          87.29
 May-26 |       147.7 |                 20.4 |          93.29 |          84.51
 Jun-26 |       157.4 |                 26.0 |          91.88 |          82.87
 Jul-26 |       166.8 |                 31.4 |          92.70 |          82.62
 Aug-26 |       182.0 |                 34.4 |          93.07 |          82.00
 Sep-26 |       190.0 |                 39.0 |          92.32 |          79.86
 Oct-26 |       198.0 |                 46.1 |          92.21 |          78.42
 Nov-26 |       199.5 |                 52.7 |          91.80 |          76.78

```

## 07_nach_bounce_streaks.sql

```text
 product_code | cibil_band | presentations | bounce_rate_pct |     top_reason     
--------------+------------+---------------+-----------------+--------------------
 AUTO         | 720-779    |           866 |           14.20 | INSUFFICIENT FUNDS
 AUTO         | 780+       |          2076 |           11.46 | INSUFFICIENT FUNDS
 AUTO         | <720       |           526 |           17.68 | INSUFFICIENT FUNDS
 BUSINESS     | 720-779    |           587 |           23.51 | INSUFFICIENT FUNDS
 BUSINESS     | 780+       |          1843 |           10.91 | INSUFFICIENT FUNDS
 BUSINESS     | <720       |           321 |           28.35 | INSUFFICIENT FUNDS
 GOLD         | 720-779    |           384 |           14.32 | INSUFFICIENT FUNDS
 GOLD         | 780+       |          1199 |           11.18 | INSUFFICIENT FUNDS
 GOLD         | <720       |           268 |           31.72 | INSUFFICIENT FUNDS
 HOME         | 720-779    |           266 |           28.95 | INSUFFICIENT FUNDS
 HOME         | 780+       |           975 |            8.92 | INSUFFICIENT FUNDS
 HOME         | <720       |           269 |           15.99 | INSUFFICIENT FUNDS
 PERSONAL     | 720-779    |          1523 |           19.70 | INSUFFICIENT FUNDS
 PERSONAL     | 780+       |          4580 |           10.07 | INSUFFICIENT FUNDS
 PERSONAL     | <720       |           897 |           22.07 | INSUFFICIENT FUNDS

 loan_id |    full_name    | product_code | cibil_score | longest_bounce_streak | from_inst | to_inst | loan_status | current_dpd | asset_classification 
---------+-----------------+--------------+-------------+-----------------------+-----------+---------+-------------+-------------+----------------------
  100196 | Gurpreet Gill   | PERSONAL     |         767 |                    22 |         1 |      22 | ACTIVE      |         604 | DOUBTFUL-1
  100217 | Ritu Agarwal    | BUSINESS     |         724 |                    20 |         3 |      22 | ACTIVE      |         513 | DOUBTFUL-1
  100198 | Amit Krishnan   | PERSONAL     |         725 |                    18 |         5 |      22 | ACTIVE      |         513 | DOUBTFUL-1
  100115 | Kavya Menon     | BUSINESS     |         681 |                    17 |         8 |      24 | ACTIVE      |         513 | DOUBTFUL-1
  100247 | Pooja Banerjee  | PERSONAL     |         878 |                    14 |         8 |      21 | ACTIVE      |         421 | SUBSTANDARD
  100092 | Imran Desai     | BUSINESS     |         847 |                    13 |        14 |      26 | ACTIVE      |         390 | SUBSTANDARD
  100243 | Shalini Chauhan | HOME         |         764 |                    13 |         9 |      21 | ACTIVE      |         270 | SUBSTANDARD
  100535 | Imran Rao       | BUSINESS     |         775 |                    12 |         4 |      15 | ACTIVE      |         329 | SUBSTANDARD
  100351 | Harleen Tiwari  | PERSONAL     |         884 |                    12 |         5 |      16 | ACTIVE      |          56 | SMA-1
  100693 | Imran Khan      | BUSINESS     |         850 |                    11 |         2 |      12 | ACTIVE      |         298 | SUBSTANDARD
  100593 | Suresh Joshi    | PERSONAL     |         746 |                    10 |         4 |      13 | ACTIVE      |         298 | SUBSTANDARD
  100296 | Neha Gill       | PERSONAL     |         691 |                     9 |        11 |      19 | ACTIVE      |         270 | SUBSTANDARD
  100855 | Nikhil Gill     | PERSONAL     |         685 |                     9 |         1 |       9 | ACTIVE      |         239 | SUBSTANDARD
  100755 | Aditya Chauhan  | AUTO         |         712 |                     9 |         3 |      11 | ACTIVE      |         209 | SUBSTANDARD
  100566 | Suresh Yadav    | BUSINESS     |         723 |                     9 |         1 |       9 | CLOSED      |             | 

```

## 08_early_warning_signals.sql

```text
 loan_id | product_code |    pos     | delay_slope | avg_delay | bounces_last3 | foir_pct | ews_score | ews_flag 
---------+--------------+------------+-------------+-----------+---------------+----------+-----------+----------
  100879 | HOME         | 1684749.38 |        4.37 |       7.2 |             2 |     51.1 |        80 | RED
  101064 | PERSONAL     | 1084096.29 |        3.03 |       8.7 |             2 |     45.5 |        70 | RED
  100900 | BUSINESS     | 1027060.92 |        4.83 |      13.2 |             2 |     36.8 |        70 | RED
  100758 | AUTO         |  665742.96 |        6.43 |      11.5 |             2 |     40.0 |        70 | RED
  100951 | PERSONAL     |  526425.26 |        6.69 |      15.0 |             3 |     27.6 |        70 | RED
  100453 | AUTO         |  481982.92 |        3.14 |       8.0 |             2 |     21.2 |        70 | RED
  100555 | PERSONAL     |  436733.69 |        7.17 |      14.2 |             3 |     37.8 |        70 | RED
  100649 | PERSONAL     |  283781.21 |        6.86 |      11.0 |             2 |     39.1 |        70 | RED
  100681 | AUTO         |  279311.59 |        4.09 |      13.2 |             2 |     12.7 |        70 | RED
  101115 | PERSONAL     |  278111.55 |        3.80 |       9.2 |             2 |     25.6 |        70 | RED
  100175 | AUTO         |  273341.41 |        4.57 |      10.0 |             2 |     28.2 |        70 | RED
  100235 | AUTO         |  261699.16 |        3.63 |       4.5 |             2 |     16.2 |        70 | RED
  101060 | BUSINESS     |  206088.90 |        5.46 |      13.8 |             3 |     23.4 |        70 | RED
  100035 | AUTO         |  156345.94 |        3.77 |      14.7 |             2 |     13.2 |        70 | RED
  100630 | PERSONAL     |  103771.37 |        4.26 |      13.2 |             2 |     19.5 |        70 | RED
  101109 | PERSONAL     |   70986.46 |        2.03 |      10.5 |             2 |      6.7 |        70 | RED
  101151 | PERSONAL     |   58396.03 |        2.20 |       5.4 |             2 |     15.1 |        70 | RED
  101106 | PERSONAL     |   51659.25 |        2.97 |       8.7 |             2 |     37.8 |        70 | RED
  100567 | PERSONAL     |   45948.51 |        2.97 |      13.7 |             2 |      3.7 |        70 | RED
  101123 | PERSONAL     |   40935.45 |        3.69 |       5.8 |             2 |     31.3 |        70 | RED

 had_bounce_in_prior_qtr | standard_accounts_at_t3 | pct_30plus_today 
-------------------------+-------------------------+------------------
 f                       |                     781 |             0.51
 t                       |                     226 |             2.65

```

## 09_underwriting_funnel_and_pricing.sql

```text
 cibil_band | applications | approval_pct | r1_cibil | r3_ltv | r4_foir | median_ask 
------------+--------------+--------------+----------+--------+---------+------------
 680-719    |          346 |         60.7 |        0 |     39 |      97 |     430500
 720-759    |          336 |         58.9 |        0 |     50 |      88 |     536000
 760-799    |          475 |         61.9 |        0 |     77 |     104 |     438000
 800+       |         1266 |         64.7 |        0 |    185 |     262 |     432500
 <680       |          377 |          0.0 |      377 |      0 |       0 |     465000
 ALL        |         2800 |         54.3 |      377 |    351 |     551 |     448500

  band   | loans | wa_rate_pct | ever_npa_pct | exp_loss_pct | risk_adj_yield_pct 
---------+-------+-------------+--------------+--------------+--------------------
 680-719 |   210 |       13.23 |         6.17 |         3.38 |               9.85
 720-759 |   198 |       12.06 |         2.31 |         1.01 |              11.05
 760-799 |   294 |       11.27 |         0.95 |         0.47 |              10.80
 800+    |   819 |       10.79 |         0.71 |         0.40 |              10.39

```

## 10_branch_officer_scorecard.sql

```text
 region |      branch_name      | officer_name | loans | disbursed_lakh | share_of_branch_pct | par30_pct | gnpa_pct | rank_in_branch | risk_quartile | volume_percentile 
--------+-----------------------+--------------+-------+----------------+---------------------+-----------+----------+----------------+---------------+-------------------
 EAST   | Kolkata Salt Lake     | Priya Das    |    44 |          288.7 |                34.2 |      0.55 |     0.55 |              1 |             1 |                66
 EAST   | Kolkata Salt Lake     | Sneha Das    |    52 |          288.3 |                34.2 |      1.78 |     1.78 |              2 |             2 |                62
 EAST   | Kolkata Salt Lake     | Rohan Sharma |    61 |          266.5 |                31.6 |      3.45 |     3.45 |              3 |             3 |                45
 EAST   | Patna Boring Road     | Karan Reddy  |    56 |          184.9 |                26.8 |      0.50 |     0.00 |              1 |             1 |                 3
 EAST   | Patna Boring Road     | Vikram Reddy |    47 |          227.4 |                32.9 |      3.28 |     0.55 |              2 |             3 |                28
 EAST   | Patna Boring Road     | Ananya Gupta |    63 |          278.0 |                40.3 |      8.62 |     8.51 |              3 |             4 |                55
 NORTH  | Delhi Karol Bagh      | Priya Iyer   |    54 |          354.0 |                39.8 |      0.64 |     0.64 |              1 |             1 |               100
 NORTH  | Delhi Karol Bagh      | Rohan Nair   |    64 |          307.0 |                34.5 |      1.70 |     0.00 |              2 |             2 |                79
 NORTH  | Delhi Karol Bagh      | Aarav Nair   |    48 |          229.2 |                25.7 |      1.88 |     1.73 |              3 |             2 |                31
 NORTH  | Lucknow Hazratganj    | Arjun Singh  |    48 |          320.4 |                41.4 |      1.94 |     0.59 |              1 |             2 |                93
 NORTH  | Lucknow Hazratganj    | Divya Kumar  |    45 |          197.2 |                25.5 |      5.13 |     5.13 |              2 |             3 |                10
 NORTH  | Lucknow Hazratganj    | Meera Kumar  |    44 |          256.1 |                33.1 |      9.90 |     8.34 |              3 |             4 |                41
 SOUTH  | Bengaluru Koramangala | Divya Patel  |    50 |          243.1 |                32.7 |      0.00 |     0.00 |              1 |             1 |                38
 SOUTH  | Bengaluru Koramangala | Arjun Mehta  |    35 |          191.0 |                25.7 |      0.00 |     0.00 |              2 |             1 |                 7
 SOUTH  | Bengaluru Koramangala | Aarav Mehta  |    59 |          308.6 |                41.6 |      8.65 |     0.21 |              3 |             4 |                86
 SOUTH  | Chennai T Nagar       | Karan Nair   |    43 |          227.1 |                29.9 |      0.92 |     0.92 |              1 |             2 |                24
 SOUTH  | Chennai T Nagar       | Ananya Iyer  |    65 |          319.8 |                42.1 |      1.20 |     1.20 |              2 |             2 |                90
 SOUTH  | Chennai T Nagar       | Meera Iyer   |    50 |          212.3 |                28.0 |      3.36 |     0.00 |              3 |             3 |                14
 SOUTH  | Hyderabad Madhapur    | Rohan Singh  |    45 |          288.7 |                39.0 |      0.24 |     0.24 |              1 |             1 |                69
 SOUTH  | Hyderabad Madhapur    | Vikram Singh |    50 |          302.2 |                40.8 |      0.50 |     0.00 |              2 |             1 |                72
 SOUTH  | Hyderabad Madhapur    | Sneha Kumar  |    43 |          150.2 |                20.3 |     10.21 |    10.21 |              3 |             4 |                 0
 WEST   | Ahmedabad Navrangpura | Ananya Patel |    50 |          243.0 |                29.0 |      1.67 |     1.54 |              1 |             2 |                34
 WEST   | Ahmedabad Navrangpura | Vikram Mehta |    47 |          285.1 |                34.1 |      5.64 |     0.00 |              2 |             3 |                59
 WEST   | Ahmedabad Navrangpura | Sneha Patel  |    59 |          308.6 |                36.9 |      7.99 |     0.00 |              3 |             4 |                83
 WEST   | Mumbai Andheri        | Priya Gupta  |    51 |          334.2 |                36.5 |      0.00 |     0.00 |              1 |             1 |                97
 WEST   | Mumbai Andheri        | Aarav Reddy  |    48 |          274.4 |                30.0 |      0.85 |     0.85 |              2 |             2 |                52
 WEST   | Mumbai Andheri        | Divya Gupta  |    52 |          306.8 |                33.5 |      2.68 |     2.68 |              3 |             3 |                76
 WEST   | Pune Hinjewadi        | Karan Sharma |    49 |          273.5 |                38.2 |      6.48 |     2.15 |              1 |             3 |                48
 WEST   | Pune Hinjewadi        | Meera Das    |    40 |          215.4 |                30.1 |      6.64 |     0.32 |              2 |             4 |                17
 WEST   | Pune Hinjewadi        | Arjun Sharma |    59 |          226.9 |                31.7 |      8.51 |     7.99 |              3 |             4 |                21

 region |      branch_name      | officer_name | loans | par30_pct 
--------+-----------------------+--------------+-------+-----------
 EAST   | Patna Boring Road     | Karan Reddy  |    56 |      0.50
 NORTH  | Delhi Karol Bagh      | Priya Iyer   |    54 |      0.64
 SOUTH  | Bengaluru Koramangala | Divya Patel  |    50 |      0.00
 WEST   | Mumbai Andheri        | Priya Gupta  |    51 |      0.00

```

## 11_prepayment_foreclosure.sql

```text
    product_name    | loans_booked | foreclosed | foreclosure_rate_pct | avg_emis_before_fc | avg_pct_tenure_run | principal_prepaid_lakh | interest_forgone_lakh 
--------------------+--------------+------------+----------------------+--------------------+--------------------+------------------------+-----------------------
 Gold Loan          |          193 |         12 |                 6.22 |               10.2 |               60.0 |                    8.3 |                   0.4
 Personal Loan      |          654 |         38 |                 5.81 |                9.8 |               39.2 |                   80.8 |                  11.6
 MSME Business Loan |          234 |         10 |                 4.27 |               11.8 |               36.9 |                   50.1 |                  10.5
 Car Loan           |          312 |         12 |                 3.85 |               10.3 |               33.6 |                   35.5 |                   6.6
 Home Loan          |          128 |          1 |                 0.78 |               23.0 |               24.0 |                   25.3 |                   8.6

```

## 12_income_recognition_provision_walk.sql

```text
 product_code | npa_accounts | npa_pos_lakh | interest_to_reverse_lakh | provision_lakh 
--------------+--------------+--------------+--------------------------+----------------
 AUTO         |            5 |        25.22 |                     1.52 |           3.95
 BUSINESS     |            7 |        35.60 |                     3.78 |          17.73
 GOLD         |            2 |         2.79 |                     0.12 |           0.42
 HOME         |            2 |        16.59 |                     0.98 |           2.49
 PERSONAL     |           14 |        28.30 |                     2.20 |           7.93
              |           30 |       108.49 |                     8.59 |          32.52

                    step                     | lakh  
---------------------------------------------+-------
 Opening provision                           | 53.87
 + New NPAs (slipped this month)             |  2.09
 + Ageing / top-up on existing NPAs          |  0.23
 +/- Standard book (new loans, amortisation) | -0.60
 - Upgrades / closures of NPAs               |  0.00
 Closing provision                           | 55.60

```

## 13_statement_of_account.sql

```text
 loan_id |  txn_date  |                narration                |  debit   |  credit  | amount_overdue 
---------+------------+-----------------------------------------+----------+----------+----------------
  100740 | 2026-01-05 | EMI #1 due                              | 32422.74 |        0 |       32422.74
  100740 | 2026-01-05 | EMI via NACH (UTRADCF4EACCB4914)        |        0 | 32422.74 |           0.00
  100740 | 2026-02-05 | EMI #2 due                              | 32422.74 |        0 |       32422.74
  100740 | 2026-02-05 | EMI via NACH (UTRADEBBBCBC96D9B)        |        0 | 32422.74 |           0.00
  100740 | 2026-03-05 | EMI #3 due                              | 32422.74 |        0 |       32422.74
  100740 | 2026-03-05 | EMI via NACH (UTR850182FFC20A32)        |        0 | 32422.74 |           0.00
  100740 | 2026-04-05 | EMI #4 due                              | 32422.74 |        0 |       32422.74
  100740 | 2026-04-05 | EMI via NACH (UTR9B1B2B88AA7F50)        |        0 | 32422.74 |           0.00
  100740 | 2026-05-05 | EMI #5 due                              | 32422.74 |        0 |       32422.74
  100740 | 2026-05-05 | NACH bounced: MANDATE CANCELLED         |        0 |        0 |       32422.74
  100740 | 2026-06-05 | EMI #6 due                              | 32422.74 |        0 |       64845.48
  100740 | 2026-06-05 | NACH bounced: INSUFFICIENT FUNDS        |        0 |        0 |       64845.48
  100740 | 2026-07-05 | EMI #7 due                              | 32422.74 |        0 |       97268.22
  100740 | 2026-07-05 | NACH bounced: PAYMENT STOPPED BY DRAWER |        0 |        0 |       97268.22
  100740 | 2026-08-05 | EMI #8 due                              | 32422.74 |        0 |      129690.96
  100740 | 2026-08-05 | NACH bounced: INSUFFICIENT FUNDS        |        0 |        0 |      129690.96
  100740 | 2026-09-05 | EMI #9 due                              | 32422.74 |        0 |      162113.70
  100740 | 2026-09-05 | NACH bounced: INSUFFICIENT FUNDS        |        0 |        0 |      162113.70
  100740 | 2026-10-05 | EMI #10 due                             | 32422.74 |        0 |      194536.44
  100740 | 2026-10-05 | NACH bounced: ACCOUNT BLOCKED           |        0 |        0 |      194536.44
  100740 | 2026-11-05 | EMI #11 due                             | 32422.74 |        0 |      226959.18
  100740 | 2026-11-05 | NACH bounced: INSUFFICIENT FUNDS        |        0 |        0 |      226959.18

```

## 14_collection_action_effectiveness.sql

```text
  action_type  | actions | cure_pct | improved_pct | rolled_fwd_pct 
---------------+---------+----------+--------------+----------------
 SMS_REMINDER  |     249 |     54.2 |         54.2 |           20.5
 TELE_CALL     |     313 |     62.6 |         62.6 |           14.4
 FIELD_VISIT   |     125 |      5.6 |         25.6 |           43.2
 DEMAND_NOTICE |      57 |      1.8 |         19.3 |           50.9
 LEGAL_NOTICE  |     126 |      0.0 |          0.8 |           15.9
 SARFAESI_13_2 |       6 |      0.0 |          0.0 |           16.7

 region |   agent_name    | cases | cure_pct | rank_in_region 
--------+-----------------+-------+----------+----------------
 EAST   | Subhash Mondal  |    63 |     52.4 |              1
 EAST   | Rina Sen        |    89 |     41.6 |              2
 EAST   | Pankaj Jha      |    63 |     34.9 |              3
 NORTH  | Rakesh Malhotra |    30 |     63.3 |              1
 NORTH  | Ajay Chaudhary  |    34 |     50.0 |              2
 NORTH  | Sunita Yadav    |    60 |     50.0 |              2
 SOUTH  | Anita Rao       |    58 |     63.8 |              1
 SOUTH  | Ravi Shetty     |    61 |     54.1 |              2
 SOUTH  | Mohan Kumar     |    79 |     53.2 |              3
 WEST   | Sachin Pawar    |    61 |     55.7 |              1
 WEST   | Nilesh Jadhav   |    81 |     51.9 |              2
 WEST   | Hetal Shah      |    59 |     30.5 |              3

```
