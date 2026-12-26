-- =============================================================================
-- File: sql/11_validate_powerbi_views.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for Power BI reporting views.
-- =============================================================================

-- 1. Row counts & primary key uniqueness
SELECT
    'vw_fact_orders' AS view_name,
    COUNT(*) AS row_count,
    COUNT(DISTINCT order_id) AS distinct_pk,
    COUNT(*) FILTER (WHERE order_id IS NULL OR customer_unique_id IS NULL) AS null_keys
FROM analytics.vw_fact_orders
UNION ALL
SELECT
    'vw_fact_order_items',
    COUNT(*),
    COUNT(DISTINCT (order_id, order_item_id)),
    COUNT(*) FILTER (WHERE order_id IS NULL OR order_item_id IS NULL OR customer_unique_id IS NULL)
FROM analytics.vw_fact_order_items
UNION ALL
SELECT
    'vw_dim_customer',
    COUNT(*),
    COUNT(DISTINCT customer_unique_id),
    COUNT(*) FILTER (WHERE customer_unique_id IS NULL)
FROM analytics.vw_dim_customer
UNION ALL
SELECT
    'vw_fact_cohort_retention',
    COUNT(*),
    COUNT(DISTINCT (cohort_month, activity_month)),
    COUNT(*) FILTER (WHERE cohort_month IS NULL OR activity_month IS NULL OR cohort_index IS NULL)
FROM analytics.vw_fact_cohort_retention;

-- 2. Delivered product revenue reconciliation (target: BRL 13,221,498.11)
SELECT
    (SELECT SUM(product_revenue) FROM analytics.vw_fact_orders WHERE is_delivered) AS fact_orders_delivered_rev,
    (SELECT SUM(item_price) FROM analytics.vw_fact_order_items) AS fact_items_delivered_rev,
    (SELECT SUM(total_product_revenue) FROM analytics.vw_dim_customer) AS dim_customer_delivered_rev,
    (SELECT SUM(product_revenue) FROM analytics.vw_fact_orders WHERE is_delivered) = 13221498.11 AS orders_match_target,
    (SELECT SUM(item_price) FROM analytics.vw_fact_order_items) = 13221498.11 AS items_match_target;

-- 3. Customer count reconciliation
SELECT
    (SELECT COUNT(*) FROM analytics.customer_level) AS customer_level_count,
    (SELECT COUNT(*) FROM analytics.vw_dim_customer) AS dim_customer_count,
    (SELECT COUNT(*) FROM analytics.customer_level) = (SELECT COUNT(*) FROM analytics.vw_dim_customer) AS customer_count_match;

-- 4. Cohort retention bounds check
SELECT
    COUNT(*) FILTER (WHERE cohort_index < 0) AS negative_cohort_index,
    COUNT(*) FILTER (WHERE retention_rate < 0 OR retention_rate > 1) AS retention_out_of_bounds,
    COUNT(*) FILTER (WHERE active_customers > cohort_size) AS active_gt_cohort_size,
    COUNT(*) FILTER (WHERE cohort_index = 0 AND retention_rate <> 1.0000) AS cohort_0_not_100pct
FROM analytics.vw_fact_cohort_retention;

-- 5. Unknown category count check
SELECT
    COUNT(*) AS unknown_category_items,
    SUM(item_price) AS unknown_category_revenue
FROM analytics.vw_fact_order_items
WHERE category_name = 'Unknown';
