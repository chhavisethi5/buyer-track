-- =============================================================================
-- File: sql/04_validate_customer_level.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for analytics.customer_level.
--          Reports per-customer mismatch counts against analytics.order_level.
-- =============================================================================

-- 1. Row count, uniqueness, NULLs, missing/extra customers
SELECT
    (SELECT COUNT(DISTINCT customer_unique_id) FROM analytics.order_level) AS src_distinct_customers,
    (SELECT COUNT(*) FROM analytics.customer_level) AS customer_level_rows,
    (SELECT COUNT(DISTINCT customer_unique_id) FROM analytics.customer_level) AS distinct_ids,
    (SELECT COUNT(*) FILTER (WHERE customer_unique_id IS NULL) FROM analytics.customer_level) AS null_ids,
    (SELECT COUNT(DISTINCT o.customer_unique_id) FROM analytics.order_level o
     WHERE NOT EXISTS (SELECT 1 FROM analytics.customer_level c WHERE c.customer_unique_id = o.customer_unique_id)) AS missing_customers,
    (SELECT COUNT(*) FROM analytics.customer_level c
     WHERE NOT EXISTS (SELECT 1 FROM analytics.order_level o WHERE o.customer_unique_id = c.customer_unique_id)) AS extra_customers;

-- 2. Grand-total status breakdown reconciliation (every order accounted for)
SELECT
    SUM(total_orders) AS total_orders,
    SUM(delivered_orders) AS delivered_orders,
    SUM(canceled_orders) AS canceled_orders,
    SUM(unavailable_orders) AS unavailable_orders,
    SUM(other_status_orders) AS other_status_orders,
    SUM(unknown_status_orders) AS unknown_status_orders,
    SUM(delivered_orders + canceled_orders + unavailable_orders + other_status_orders + unknown_status_orders) AS status_sum,
    SUM(total_orders) = SUM(delivered_orders + canceled_orders + unavailable_orders + other_status_orders + unknown_status_orders) AS status_sum_matches,
    SUM(non_canceled_orders) AS non_canceled_orders,
    SUM(completed_purchase_orders) AS completed_purchase_orders,
    SUM(orders_with_item_data) AS orders_with_item_data
FROM analytics.customer_level;

-- 3. Per-customer mismatch counts (NULL-safe via IS DISTINCT FROM)
WITH src_cust AS (
    SELECT
        customer_unique_id,
        COUNT(*)::bigint AS total_orders,
        COUNT(*) FILTER (WHERE order_status = 'delivered')::bigint AS delivered_orders,
        COUNT(*) FILTER (WHERE order_status = 'canceled')::bigint AS canceled_orders,
        COUNT(*) FILTER (WHERE order_status = 'unavailable')::bigint AS unavailable_orders,
        COUNT(*) FILTER (WHERE order_status IN ('shipped', 'invoiced', 'processing', 'created', 'approved'))::bigint AS other_status_orders,
        COUNT(*) FILTER (WHERE order_status IS NULL OR order_status NOT IN ('delivered', 'canceled', 'unavailable', 'shipped', 'invoiced', 'processing', 'created', 'approved'))::bigint AS unknown_status_orders,
        COUNT(*) FILTER (WHERE COALESCE(order_status, '') NOT IN ('canceled', 'unavailable'))::bigint AS non_canceled_orders,
        COUNT(*) FILTER (WHERE order_status = 'delivered')::bigint AS completed_purchase_orders,
        COUNT(*) FILTER (WHERE order_status = 'delivered' AND product_revenue IS NOT NULL AND total_freight IS NOT NULL)::bigint AS orders_with_item_data,
        MIN(order_purchase_timestamp::date) FILTER (WHERE order_status = 'delivered' AND order_purchase_timestamp IS NOT NULL) AS first_purchase_date,
        MAX(order_purchase_timestamp::date) FILTER (WHERE order_status = 'delivered' AND order_purchase_timestamp IS NOT NULL) AS last_purchase_date,
        SUM(product_revenue) FILTER (WHERE order_status = 'delivered')::numeric(12, 2) AS total_product_revenue,
        SUM(total_freight) FILTER (WHERE order_status = 'delivered')::numeric(12, 2) AS total_freight,
        COALESCE(SUM(item_count) FILTER (WHERE order_status = 'delivered'), 0)::bigint AS total_items_purchased,
        COALESCE(SUM(review_count) FILTER (WHERE order_status = 'delivered'), 0)::bigint AS total_reviews,
        (
            SUM(average_review_score * review_count) FILTER (WHERE order_status = 'delivered' AND review_count > 0)
            / NULLIF(SUM(review_count) FILTER (WHERE order_status = 'delivered' AND review_count > 0), 0)
        )::numeric(4, 2) AS average_review_score
    FROM analytics.order_level
    GROUP BY customer_unique_id
),
src_loc AS (
    SELECT customer_unique_id, customer_city, customer_state
    FROM (
        SELECT
            customer_unique_id, customer_city, customer_state,
            ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY order_purchase_timestamp DESC NULLS LAST, order_id DESC) AS rn
        FROM analytics.order_level
    ) r
    WHERE rn = 1
),
bounds AS (
    SELECT MAX(order_purchase_timestamp)::date AS analysis_date
    FROM analytics.order_level
)
SELECT
    COUNT(*) FILTER (WHERE c.total_orders IS DISTINCT FROM s.total_orders) AS total_orders_mismatches,
    COUNT(*) FILTER (WHERE c.delivered_orders IS DISTINCT FROM s.delivered_orders) AS delivered_orders_mismatches,
    COUNT(*) FILTER (WHERE c.canceled_orders IS DISTINCT FROM s.canceled_orders) AS canceled_orders_mismatches,
    COUNT(*) FILTER (WHERE c.unavailable_orders IS DISTINCT FROM s.unavailable_orders) AS unavailable_orders_mismatches,
    COUNT(*) FILTER (WHERE c.other_status_orders IS DISTINCT FROM s.other_status_orders) AS other_status_orders_mismatches,
    COUNT(*) FILTER (WHERE c.unknown_status_orders IS DISTINCT FROM s.unknown_status_orders) AS unknown_status_orders_mismatches,
    COUNT(*) FILTER (WHERE c.non_canceled_orders IS DISTINCT FROM s.non_canceled_orders) AS non_canceled_orders_mismatches,
    COUNT(*) FILTER (WHERE c.completed_purchase_orders IS DISTINCT FROM s.completed_purchase_orders) AS completed_purchase_orders_mismatches,
    COUNT(*) FILTER (WHERE c.orders_with_item_data IS DISTINCT FROM s.orders_with_item_data) AS orders_with_item_data_mismatches,
    COUNT(*) FILTER (WHERE c.total_product_revenue IS DISTINCT FROM s.total_product_revenue) AS total_product_revenue_mismatches,
    COUNT(*) FILTER (WHERE c.total_freight IS DISTINCT FROM s.total_freight) AS total_freight_mismatches,
    COUNT(*) FILTER (WHERE c.total_spend IS DISTINCT FROM (s.total_product_revenue + s.total_freight)::numeric(12, 2)) AS total_spend_mismatches,
    COUNT(*) FILTER (WHERE c.average_order_value IS DISTINCT FROM ((s.total_product_revenue + s.total_freight) / NULLIF(s.orders_with_item_data, 0))::numeric(12, 2)) AS aov_mismatches,
    COUNT(*) FILTER (WHERE c.total_items_purchased IS DISTINCT FROM s.total_items_purchased) AS total_items_mismatches,
    COUNT(*) FILTER (WHERE c.total_reviews IS DISTINCT FROM s.total_reviews) AS total_reviews_mismatches,
    COUNT(*) FILTER (WHERE c.average_review_score IS DISTINCT FROM s.average_review_score) AS weighted_review_score_mismatches,
    COUNT(*) FILTER (WHERE c.first_purchase_date IS DISTINCT FROM s.first_purchase_date) AS first_date_mismatches,
    COUNT(*) FILTER (WHERE c.last_purchase_date IS DISTINCT FROM s.last_purchase_date) AS last_date_mismatches,
    COUNT(*) FILTER (WHERE c.analysis_date IS DISTINCT FROM b.analysis_date) AS analysis_date_mismatches,
    COUNT(*) FILTER (WHERE c.days_since_last_purchase IS DISTINCT FROM (b.analysis_date - s.last_purchase_date)::integer) AS recency_mismatches,
    COUNT(*) FILTER (WHERE c.customer_city IS DISTINCT FROM l.customer_city) AS location_city_mismatches,
    COUNT(*) FILTER (WHERE c.customer_state IS DISTINCT FROM l.customer_state) AS location_state_mismatches
FROM analytics.customer_level c
JOIN src_cust s ON c.customer_unique_id = s.customer_unique_id
JOIN src_loc l ON c.customer_unique_id = l.customer_unique_id
CROSS JOIN bounds b;

-- 4. NULL handling for customers with 0 completed purchases & date validity
SELECT
    COUNT(*) FILTER (WHERE completed_purchase_orders = 0) AS customers_no_completed_purchases,
    COUNT(*) FILTER (WHERE completed_purchase_orders = 0 AND (total_spend IS NOT NULL OR average_order_value IS NOT NULL OR first_purchase_date IS NOT NULL OR last_purchase_date IS NOT NULL OR days_since_last_purchase IS NOT NULL)) AS bad_non_null_when_no_completed,
    COUNT(*) FILTER (WHERE first_purchase_date > last_purchase_date) AS inverted_dates,
    COUNT(*) FILTER (WHERE customer_lifetime_days < 0) AS negative_lifetime_days,
    COUNT(*) FILTER (WHERE days_since_last_purchase < 0) AS negative_recency_days
FROM analytics.customer_level;

-- 5. Monetary & score column types
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale
FROM information_schema.columns
WHERE table_schema = 'analytics'
  AND table_name = 'customer_level'
  AND column_name IN (
      'total_product_revenue',
      'total_freight',
      'total_spend',
      'average_order_value',
      'average_review_score'
  )
ORDER BY column_name;
