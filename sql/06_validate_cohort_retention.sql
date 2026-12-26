-- =============================================================================
-- File: sql/06_validate_cohort_retention.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for analytics.cohort_retention.
-- =============================================================================

-- 1. Table exists and is non-empty; key range summary
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT cohort_month) AS distinct_cohorts,
    MIN(cohort_month) AS min_cohort_month,
    MAX(cohort_month) AS max_cohort_month,
    MAX(activity_month) AS max_activity_month,
    MIN(cohort_index) AS min_cohort_index,
    MAX(cohort_index) AS max_cohort_index
FROM analytics.cohort_retention;

-- 2. Duplicate checks on (cohort_month, activity_month) and (cohort_month, cohort_index)
SELECT
    COUNT(*) - COUNT(DISTINCT (cohort_month, activity_month)) AS dup_cohort_activity_pairs,
    COUNT(*) - COUNT(DISTINCT (cohort_month, cohort_index)) AS dup_cohort_index_pairs
FROM analytics.cohort_retention;

-- 3. Logical invariants: NULLs, bounds, cohort_index arithmetic, and retention rate
SELECT
    COUNT(*) FILTER (
        WHERE cohort_month IS NULL
           OR activity_month IS NULL
           OR cohort_index IS NULL
           OR cohort_size IS NULL
           OR active_customers IS NULL
           OR retention_rate IS NULL
    ) AS null_required_values,
    COUNT(*) FILTER (WHERE cohort_index < 0) AS negative_cohort_index,
    COUNT(*) FILTER (WHERE activity_month < cohort_month) AS activity_before_cohort,
    COUNT(*) FILTER (
        WHERE cohort_index IS DISTINCT FROM (
            (EXTRACT(YEAR FROM activity_month)::integer - EXTRACT(YEAR FROM cohort_month)::integer) * 12
            + (EXTRACT(MONTH FROM activity_month)::integer - EXTRACT(MONTH FROM cohort_month)::integer)
        )
    ) AS cohort_index_mismatches,
    COUNT(*) FILTER (WHERE active_customers > cohort_size) AS active_gt_cohort_size,
    COUNT(*) FILTER (WHERE retention_rate < 0 OR retention_rate > 1) AS retention_out_of_bounds,
    COUNT(*) FILTER (WHERE cohort_index = 0 AND retention_rate <> 1.0000) AS cohort_0_not_100pct,
    COUNT(*) FILTER (
        WHERE activity_month > (
            SELECT DATE_TRUNC('month', MAX(order_purchase_timestamp))::date
            FROM analytics.order_level
            WHERE order_status = 'delivered'
        )
    ) AS future_activity_months,
    COUNT(*) FILTER (
        WHERE retention_rate IS DISTINCT FROM (active_customers::numeric / NULLIF(cohort_size, 0))::numeric(6, 4)
    ) AS retention_rate_mismatches
FROM analytics.cohort_retention;

-- 4. Independent reconciliation of combinations, cohort_size, and active_customers
WITH src_delivered AS (
    SELECT
        customer_unique_id,
        DATE_TRUNC('month', order_purchase_timestamp)::date AS activity_month
    FROM analytics.order_level
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp IS NOT NULL
),
src_first AS (
    SELECT customer_unique_id, MIN(activity_month) AS cohort_month
    FROM src_delivered
    GROUP BY customer_unique_id
),
src_sizes AS (
    SELECT cohort_month, COUNT(*)::bigint AS expected_cohort_size
    FROM src_first
    GROUP BY cohort_month
),
src_active AS (
    SELECT
        f.cohort_month,
        d.activity_month,
        COUNT(DISTINCT d.customer_unique_id)::bigint AS expected_active_customers
    FROM src_delivered d
    JOIN src_first f ON d.customer_unique_id = f.customer_unique_id
    GROUP BY f.cohort_month, d.activity_month
)
SELECT
    (SELECT COUNT(*) FROM src_active a
     WHERE NOT EXISTS (SELECT 1 FROM analytics.cohort_retention c WHERE c.cohort_month = a.cohort_month AND c.activity_month = a.activity_month)) AS missing_combinations,
    (SELECT COUNT(*) FROM analytics.cohort_retention c
     WHERE NOT EXISTS (SELECT 1 FROM src_active a WHERE a.cohort_month = c.cohort_month AND a.activity_month = c.activity_month)) AS unexpected_combinations,
    COUNT(*) FILTER (WHERE c.cohort_size IS DISTINCT FROM s.expected_cohort_size) AS cohort_size_mismatches,
    COUNT(*) FILTER (WHERE c.active_customers IS DISTINCT FROM a.expected_active_customers) AS active_customers_mismatches,
    (SELECT SUM(cohort_size) FROM analytics.cohort_retention WHERE cohort_index = 0) AS total_cohort_0_customers,
    (SELECT COUNT(DISTINCT customer_unique_id) FROM src_delivered) AS src_delivered_customers
FROM analytics.cohort_retention c
LEFT JOIN src_sizes s ON c.cohort_month = s.cohort_month
LEFT JOIN src_active a ON c.cohort_month = a.cohort_month AND c.activity_month = a.activity_month;

-- 5. Verify SQL data types
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale
FROM information_schema.columns
WHERE table_schema = 'analytics'
  AND table_name = 'cohort_retention'
ORDER BY ordinal_position;
