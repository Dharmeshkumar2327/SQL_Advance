-- =====================================================================
-- 03 Asset quality: DPD buckets, GNPA / NNPA and Provision Coverage Ratio
-- Skills: conditional aggregation, enum ordering, CROSSTAB-style pivot
-- GNPA% = NPA POS / total POS
-- NNPA% = (NPA POS - NPA provisions) / (total POS - NPA provisions)
-- PCR   = NPA provisions / NPA POS
-- =====================================================================
SET search_path TO lending;

-- (a) DPD bucket mix by product (POS in lakh)
SELECT coalesce(product_code, 'TOTAL') AS product,
       round(SUM(pos) FILTER (WHERE dpd_bucket = '0 Current') / 1e5, 1) AS "Current",
       round(SUM(pos) FILTER (WHERE dpd_bucket = '1-30')      / 1e5, 1) AS "1-30",
       round(SUM(pos) FILTER (WHERE dpd_bucket = '31-60')     / 1e5, 1) AS "31-60",
       round(SUM(pos) FILTER (WHERE dpd_bucket = '61-90')     / 1e5, 1) AS "61-90",
       round(SUM(pos) FILTER (WHERE dpd > 90)                 / 1e5, 1) AS "90+",
       round(100.0 * SUM(pos) FILTER (WHERE dpd > 30) / SUM(pos), 2)    AS "PAR30 %"
FROM v_current_book
GROUP BY ROLLUP (product_code)
ORDER BY product_code NULLS LAST;

-- (b) Headline ratios over the last 12 month-ends
WITH m AS (
    SELECT month_end,
           SUM(pos)                                                            AS pos,
           SUM(pos)              FILTER (WHERE asset_classification >= 'SUBSTANDARD') AS npa_pos,
           SUM(provision_amount) FILTER (WHERE asset_classification >= 'SUBSTANDARD') AS npa_prov,
           SUM(provision_amount)                                               AS total_prov
    FROM loan_month_end
    WHERE month_end > fn_as_of() - INTERVAL '12 months'
    GROUP BY month_end
)
SELECT month_end,
       round(pos / 1e7, 2)                                                       AS book_cr,
       round(100.0 * coalesce(npa_pos, 0) / pos, 2)                              AS gnpa_pct,
       round(100.0 * (coalesce(npa_pos, 0) - coalesce(npa_prov, 0))
                   / (pos - coalesce(npa_prov, 0)), 2)                           AS nnpa_pct,
       round(100.0 * npa_prov / NULLIF(npa_pos, 0), 1)                           AS pcr_pct,
       round(total_prov / 1e5, 1)                                                AS total_provision_lakh
FROM m
ORDER BY month_end;
