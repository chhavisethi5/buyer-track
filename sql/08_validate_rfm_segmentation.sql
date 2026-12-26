-- =============================================================================
-- File: sql/08_validate_rfm_segmentation.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for analytics.rfm_segmentation.
-- =============================================================================

-- 1. Row count, uniqueness, NULLs in required fields, missing/extra customers
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_unique_id) AS distinct_customers,
    COUNT(*) FILTER (WHERE customer_unique_id IS NULL OR analysis_date IS NULL OR customer_segment IS NULL) AS null_required_fields,
    (SELECT COUNT(*) FROM analytics.customer_level) AS customer_level_rows,
    (SELECT COUNT(*) FROM analytics.customer_level c
     WHERE NOT EXISTS (SELECT 1 FROM analytics.rfm_segmentation r WHERE r.customer_unique_id = c.customer_unique_id)) AS missing_customers,
    (SELECT COUNT(*) FROM analytics.rfm_segmentation r
     WHERE NOT EXISTS (SELECT 1 FROM analytics.customer_level c WHERE c.customer_unique_id = r.customer_unique_id)) AS extra_customers
FROM analytics.rfm_segmentation;

-- 2. Independent metric reconciliation against analytics.customer_level
SELECT
    COUNT(*) FILTER (WHERE r.analysis_date IS DISTINCT FROM c.analysis_date) AS analysis_date_mismatches,
    COUNT(*) FILTER (WHERE r.recency_days IS DISTINCT FROM c.days_since_last_purchase) AS recency_mismatches,
    COUNT(*) FILTER (WHERE r.frequency IS DISTINCT FROM c.completed_purchase_orders) AS frequency_mismatches,
    COUNT(*) FILTER (WHERE r.monetary_value IS DISTINCT FROM c.total_spend) AS monetary_mismatches
FROM analytics.rfm_segmentation r
JOIN analytics.customer_level c
    ON r.customer_unique_id = c.customer_unique_id;

-- 3. Score validity, unscored customer handling, rfm_score format, and segment validity
SELECT
    COUNT(*) FILTER (WHERE frequency = 0 AND (recency_score IS NOT NULL OR frequency_score IS NOT NULL OR monetary_score IS NOT NULL OR rfm_score IS NOT NULL OR customer_segment <> 'No Completed Purchase')) AS bad_unscored_customers,
    COUNT(*) FILTER (WHERE frequency > 0 AND (recency_score NOT BETWEEN 1 AND 5 OR frequency_score NOT BETWEEN 1 AND 5 OR monetary_score NOT BETWEEN 1 AND 5 OR recency_score IS NULL OR frequency_score IS NULL OR monetary_score IS NULL)) AS bad_score_range,
    COUNT(*) FILTER (WHERE recency_score IS NOT NULL AND rfm_score IS DISTINCT FROM (recency_score::text || frequency_score::text || monetary_score::text)) AS rfm_score_mismatches,
    COUNT(*) FILTER (WHERE customer_segment NOT IN (
        'No Completed Purchase', 'Champions', 'Cannot Lose Them', 'Loyal Customers',
        'Potential Loyalists', 'New Customers', 'At Risk', 'Customers Needing Attention',
        'Hibernating', 'Others'
    )) AS invalid_segment_names
FROM analytics.rfm_segmentation;

-- 4. Tie-consistency & frequency-band rule checks
SELECT
    (SELECT COUNT(*) FROM (
        SELECT recency_days FROM analytics.rfm_segmentation
        WHERE recency_score IS NOT NULL
        GROUP BY recency_days HAVING COUNT(DISTINCT recency_score) > 1
    ) t) AS recency_tie_conflicts,
    (SELECT COUNT(*) FROM (
        SELECT frequency FROM analytics.rfm_segmentation
        WHERE frequency_score IS NOT NULL
        GROUP BY frequency HAVING COUNT(DISTINCT frequency_score) > 1
    ) t) AS frequency_tie_conflicts,
    (SELECT COUNT(*) FROM (
        SELECT monetary_value FROM analytics.rfm_segmentation
        WHERE monetary_score IS NOT NULL
        GROUP BY monetary_value HAVING COUNT(DISTINCT monetary_score) > 1
    ) t) AS monetary_tie_conflicts,
    (SELECT COUNT(*) FROM analytics.rfm_segmentation
     WHERE frequency_score IS NOT NULL
       AND frequency_score IS DISTINCT FROM (
           CASE
               WHEN frequency = 1 THEN 1
               WHEN frequency = 2 THEN 2
               WHEN frequency = 3 THEN 3
               WHEN frequency BETWEEN 4 AND 5 THEN 4
               WHEN frequency >= 6 THEN 5
           END
       )) AS frequency_band_mismatches;

-- 4b. Scoring direction monotonicity checks (lower recency_days -> >= recency_score; higher monetary -> >= monetary_score)
WITH rec_ord AS (
    SELECT
        recency_days,
        recency_score,
        LAG(recency_score) OVER (ORDER BY recency_days DESC) AS prev_score
    FROM analytics.rfm_segmentation
    WHERE recency_score IS NOT NULL
),
mon_ord AS (
    SELECT
        monetary_value,
        monetary_score,
        LAG(monetary_score) OVER (ORDER BY monetary_value ASC) AS prev_score
    FROM analytics.rfm_segmentation
    WHERE monetary_score IS NOT NULL
)
SELECT
    (SELECT COUNT(*) FROM rec_ord WHERE prev_score IS NOT NULL AND recency_score < prev_score) AS recency_direction_violations,
    (SELECT COUNT(*) FROM mon_ord WHERE prev_score IS NOT NULL AND monetary_score < prev_score) AS monetary_direction_violations;

-- 4c. Independent segment rule & unscored validation
WITH expected AS (
    SELECT
        customer_unique_id,
        recency_score,
        customer_segment,
        CASE
            WHEN recency_score IS NULL OR frequency_score IS NULL OR monetary_score IS NULL THEN 'No Completed Purchase'
            WHEN recency_score >= 4 AND frequency_score >= 4 AND monetary_score >= 4 THEN 'Champions'
            WHEN recency_score <= 2 AND frequency_score >= 4 AND monetary_score >= 4 THEN 'Cannot Lose Them'
            WHEN recency_score >= 3 AND frequency_score >= 4 THEN 'Loyal Customers'
            WHEN recency_score >= 4 AND frequency_score BETWEEN 2 AND 3 THEN 'Potential Loyalists'
            WHEN recency_score = 5  AND frequency_score = 1 THEN 'New Customers'
            WHEN recency_score <= 2 AND frequency_score >= 3 THEN 'At Risk'
            WHEN recency_score = 3  AND frequency_score BETWEEN 2 AND 3 THEN 'Customers Needing Attention'
            WHEN recency_score <= 2 AND frequency_score <= 2 THEN 'Hibernating'
            ELSE 'Others'
        END AS expected_segment
    FROM analytics.rfm_segmentation
)
SELECT
    COUNT(*) FILTER (WHERE customer_segment IS DISTINCT FROM expected_segment) AS segment_rule_mismatches,
    COUNT(*) FILTER (WHERE recency_score IS NULL AND customer_segment IS DISTINCT FROM 'No Completed Purchase') AS unscored_segment_mismatches
FROM expected;

-- 5. Individual RFM score distributions (eligible customers only)
SELECT 'recency_score' AS metric, recency_score AS score, COUNT(*) AS customer_count
FROM analytics.rfm_segmentation WHERE recency_score IS NOT NULL GROUP BY recency_score
UNION ALL
SELECT 'frequency_score', frequency_score, COUNT(*)
FROM analytics.rfm_segmentation WHERE frequency_score IS NOT NULL GROUP BY frequency_score
UNION ALL
SELECT 'monetary_score', monetary_score, COUNT(*)
FROM analytics.rfm_segmentation WHERE monetary_score IS NOT NULL GROUP BY monetary_score
ORDER BY metric, score;

-- 6. Segment distribution (should sum to 96,096)
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers
FROM analytics.rfm_segmentation
GROUP BY customer_segment
ORDER BY customer_count DESC;

-- 7. Verify column data types
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale
FROM information_schema.columns
WHERE table_schema = 'analytics'
  AND table_name = 'rfm_segmentation'
ORDER BY ordinal_position;
