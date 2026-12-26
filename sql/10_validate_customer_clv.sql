-- =============================================================================
-- File: sql/10_validate_customer_clv.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for analytics.customer_clv.
-- =============================================================================

-- 1. Row count, uniqueness, missing/extra customers
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_unique_id) AS distinct_customers,
    (SELECT COUNT(*) FROM analytics.customer_level) AS customer_level_rows,
    (SELECT COUNT(*) FROM analytics.customer_level c
     WHERE NOT EXISTS (SELECT 1 FROM analytics.customer_clv v WHERE v.customer_unique_id = c.customer_unique_id)) AS missing_customers,
    (SELECT COUNT(*) FROM analytics.customer_clv v
     WHERE NOT EXISTS (SELECT 1 FROM analytics.customer_level c WHERE c.customer_unique_id = v.customer_unique_id)) AS extra_customers
FROM analytics.customer_clv;

-- 2. Independent metric reconciliation against analytics.customer_level
SELECT
    COUNT(*) FILTER (WHERE v.analysis_date IS DISTINCT FROM c.analysis_date) AS analysis_date_mismatches,
    COUNT(*) FILTER (WHERE v.completed_purchase_orders IS DISTINCT FROM c.completed_purchase_orders) AS completed_orders_mismatches,
    COUNT(*) FILTER (WHERE v.total_product_revenue IS DISTINCT FROM c.total_product_revenue) AS product_revenue_mismatches,
    COUNT(*) FILTER (WHERE v.total_freight IS DISTINCT FROM c.total_freight) AS freight_mismatches,
    COUNT(*) FILTER (WHERE v.historical_clv IS DISTINCT FROM c.total_spend) AS clv_mismatches,
    COUNT(*) FILTER (WHERE v.average_order_value IS DISTINCT FROM c.average_order_value) AS aov_mismatches,
    COUNT(*) FILTER (WHERE v.customer_lifetime_days IS DISTINCT FROM c.customer_lifetime_days) AS lifetime_days_mismatches,
    COUNT(*) FILTER (WHERE v.customer_age_months IS DISTINCT FROM (c.customer_lifetime_days / 30.4375)::numeric(10, 2)) AS age_months_mismatches,
    COUNT(*) FILTER (
        WHERE v.purchase_frequency_per_month IS DISTINCT FROM (
            CASE
                WHEN (c.customer_lifetime_days / 30.4375)::numeric(10, 2) > 0
                    THEN (c.completed_purchase_orders::numeric / (c.customer_lifetime_days / 30.4375)::numeric(10, 2))::numeric(10, 4)
                ELSE NULL
            END
        )
    ) AS frequency_per_month_mismatches
FROM analytics.customer_clv v
JOIN analytics.customer_level c
    ON v.customer_unique_id = c.customer_unique_id;

-- 3. NULL handling, negative checks, zero-month lifetime, and segment validity
SELECT
    COUNT(*) FILTER (WHERE completed_purchase_orders = 0 AND (historical_clv IS NOT NULL OR customer_age_months IS NOT NULL OR purchase_frequency_per_month IS NOT NULL OR customer_value_segment <> 'No Completed Purchase')) AS bad_unscored_rows,
    COUNT(*) FILTER (WHERE customer_age_months = 0 AND purchase_frequency_per_month IS NOT NULL) AS bad_zero_month_freq,
    COUNT(*) FILTER (WHERE historical_clv < 0 OR total_product_revenue < 0 OR total_freight < 0 OR average_order_value < 0) AS negative_monetary_values,
    COUNT(*) FILTER (WHERE purchase_frequency_per_month <= 0) AS invalid_frequencies,
    COUNT(*) FILTER (WHERE customer_value_segment NOT IN ('High Value', 'Medium Value', 'Low Value', 'No Completed Purchase')) AS invalid_segments,
    (SELECT COUNT(*) FROM (
        SELECT historical_clv FROM analytics.customer_clv
        WHERE historical_clv IS NOT NULL
        GROUP BY historical_clv HAVING COUNT(DISTINCT customer_value_segment) > 1
    ) t) AS clv_tie_conflicts
FROM analytics.customer_clv;

-- 4. Value segment distribution (should sum to 96,096)
SELECT
    customer_value_segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
    MIN(historical_clv) AS min_clv,
    MAX(historical_clv) AS max_clv
FROM analytics.customer_clv
GROUP BY customer_value_segment
ORDER BY customer_count DESC;

-- 5. Verify SQL data types
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale
FROM information_schema.columns
WHERE table_schema = 'analytics'
  AND table_name = 'customer_clv'
ORDER BY ordinal_position;
