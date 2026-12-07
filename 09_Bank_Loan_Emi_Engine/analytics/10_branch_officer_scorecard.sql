-- =====================================================================
-- 10 Branch & loan-officer scorecard
-- Skills: RANK within partition, NTILE quartiles, PERCENT_RANK,
--         share-of-parent with window SUM, DISTINCT ON
-- =====================================================================
SET search_path TO lending;

WITH officer AS (
    SELECT b.region, b.branch_name, o.officer_id, o.officer_name,
           COUNT(*)                                                            AS loans,
           SUM(l.principal)                                                    AS disbursed,
           SUM(cb.pos)                                                         AS pos,
           SUM(cb.pos) FILTER (WHERE cb.asset_classification >= 'SUBSTANDARD') AS npa_pos,
           SUM(cb.pos) FILTER (WHERE cb.dpd > 30)                              AS par30_pos
    FROM loans l
    JOIN loan_officers o USING (officer_id)
    JOIN branches b      ON b.branch_id = l.branch_id
    LEFT JOIN v_current_book cb USING (loan_id)
    GROUP BY b.region, b.branch_name, o.officer_id, o.officer_name
),
kpi AS (
    SELECT *,
           round(100.0 * coalesce(npa_pos, 0)   / NULLIF(pos, 0), 2) AS gnpa_pct,
           round(100.0 * coalesce(par30_pos, 0) / NULLIF(pos, 0), 2) AS par30_pct,
           round(100.0 * disbursed / SUM(disbursed) OVER (PARTITION BY branch_name), 1) AS share_of_branch_pct
    FROM officer
)
SELECT region, branch_name, officer_name, loans,
       round(disbursed / 1e5, 1)                                                  AS disbursed_lakh,
       share_of_branch_pct, par30_pct, gnpa_pct,
       RANK()  OVER (PARTITION BY branch_name ORDER BY par30_pct, disbursed DESC) AS rank_in_branch,
       NTILE(4) OVER (ORDER BY par30_pct)                                         AS risk_quartile,   -- 4 = worst
       round(PERCENT_RANK() OVER (ORDER BY disbursed)::numeric * 100)             AS volume_percentile
FROM kpi
ORDER BY region, branch_name, rank_in_branch;

-- Best officer per region (lowest PAR30 with at least 15 loans)
SELECT DISTINCT ON (region) region, branch_name, officer_name, loans, par30_pct
FROM (
    SELECT b.region, b.branch_name, o.officer_name, COUNT(*) AS loans,
           round(100.0 * coalesce(SUM(cb.pos) FILTER (WHERE cb.dpd > 30), 0) / NULLIF(SUM(cb.pos), 0), 2) AS par30_pct
    FROM loans l JOIN loan_officers o USING (officer_id) JOIN branches b ON b.branch_id = l.branch_id
    LEFT JOIN v_current_book cb USING (loan_id)
    GROUP BY 1, 2, 3
    HAVING COUNT(*) >= 15
) x
ORDER BY region, par30_pct, loans DESC;
