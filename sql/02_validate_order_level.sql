-- =============================================================================
-- File: sql/02_validate_order_level.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Read-only validation suite for analytics.order_level.
-- =============================================================================

-- 1. Row count vs clean.orders
SELECT
    (SELECT COUNT(*) FROM clean.orders) AS clean_orders_count,
    (SELECT COUNT(*) FROM analytics.order_level) AS order_level_count,
    (SELECT COUNT(*) FROM clean.orders) = (SELECT COUNT(*) FROM analytics.order_level) AS row_count_match;

-- 2. order_id uniqueness and NULL check
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS distinct_order_ids,
    COUNT(*) FILTER (WHERE order_id IS NULL) AS null_order_ids
FROM analytics.order_level;

-- 3 & 4. Missing orders / extra orders relative to clean.orders
SELECT
    (SELECT COUNT(*) FROM clean.orders o
     WHERE NOT EXISTS (SELECT 1 FROM analytics.order_level a WHERE a.order_id = o.order_id)) AS missing_from_analytics,
    (SELECT COUNT(*) FROM analytics.order_level a
     WHERE NOT EXISTS (SELECT 1 FROM clean.orders o WHERE o.order_id = a.order_id)) AS extra_in_analytics;

-- 5. customer_unique_id population check
SELECT
    COUNT(*) FILTER (WHERE customer_unique_id IS NULL) AS null_customer_unique_id
FROM analytics.order_level;

-- 6 & 7. Reconciliation of item, payment, and review totals (no fan-out/inflation)
SELECT
    'product_revenue' AS metric,
    (SELECT SUM(price::numeric(12, 2)) FROM clean.order_items) AS source_total,
    (SELECT SUM(product_revenue) FROM analytics.order_level) AS analytics_total,
    (SELECT SUM(price::numeric(12, 2)) FROM clean.order_items) = (SELECT SUM(product_revenue) FROM analytics.order_level) AS matches
UNION ALL
SELECT
    'total_freight',
    (SELECT SUM(freight_value::numeric(12, 2)) FROM clean.order_items),
    (SELECT SUM(total_freight) FROM analytics.order_level),
    (SELECT SUM(freight_value::numeric(12, 2)) FROM clean.order_items) = (SELECT SUM(total_freight) FROM analytics.order_level)
UNION ALL
SELECT
    'item_count',
    (SELECT COUNT(*) FROM clean.order_items),
    (SELECT SUM(item_count) FROM analytics.order_level),
    (SELECT COUNT(*) FROM clean.order_items) = (SELECT SUM(item_count) FROM analytics.order_level)
UNION ALL
SELECT
    'total_payment_value',
    (SELECT SUM(payment_value::numeric(12, 2)) FROM clean.order_payments),
    (SELECT SUM(total_payment_value) FROM analytics.order_level),
    (SELECT SUM(payment_value::numeric(12, 2)) FROM clean.order_payments) = (SELECT SUM(total_payment_value) FROM analytics.order_level)
UNION ALL
SELECT
    'payment_count',
    (SELECT COUNT(*) FROM clean.order_payments),
    (SELECT SUM(payment_count) FROM analytics.order_level),
    (SELECT COUNT(*) FROM clean.order_payments) = (SELECT SUM(payment_count) FROM analytics.order_level)
UNION ALL
SELECT
    'review_count',
    (SELECT COUNT(*) FROM clean.order_reviews),
    (SELECT SUM(review_count) FROM analytics.order_level),
    (SELECT COUNT(*) FROM clean.order_reviews) = (SELECT SUM(review_count) FROM analytics.order_level);

-- 8. Verify monetary column data types in analytics.order_level
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale
FROM information_schema.columns
WHERE table_schema = 'analytics'
  AND table_name = 'order_level'
  AND column_name IN (
      'product_revenue',
      'total_freight',
      'total_item_value',
      'total_payment_value',
      'average_review_score'
  )
ORDER BY column_name;

-- 9. Missing child-table records summary
SELECT
    COUNT(*) FILTER (WHERE item_count = 0) AS orders_without_items,
    COUNT(*) FILTER (WHERE payment_count = 0) AS orders_without_payments,
    COUNT(*) FILTER (WHERE review_count = 0) AS orders_without_reviews
FROM analytics.order_level;

-- 10. Per-order reconciliation checks (NULL-safe via IS DISTINCT FROM)
WITH src_items AS (
    SELECT
        order_id,
        COUNT(*)::bigint AS item_count,
        SUM(price::numeric(12, 2))::numeric(12, 2) AS product_revenue,
        SUM(freight_value::numeric(12, 2))::numeric(12, 2) AS total_freight,
        (SUM(price::numeric(12, 2)) + SUM(freight_value::numeric(12, 2)))::numeric(12, 2) AS total_item_value
    FROM clean.order_items
    GROUP BY order_id
),
src_payments AS (
    SELECT
        order_id,
        COUNT(*)::bigint AS payment_count,
        SUM(payment_value::numeric(12, 2))::numeric(12, 2) AS total_payment_value
    FROM clean.order_payments
    GROUP BY order_id
),
src_reviews AS (
    SELECT
        order_id,
        COUNT(*)::bigint AS review_count,
        AVG(review_score)::numeric(4, 2) AS average_review_score
    FROM clean.order_reviews
    GROUP BY order_id
)
SELECT
    COUNT(*) FILTER (WHERE a.item_count IS DISTINCT FROM COALESCE(i.item_count, 0)) AS item_count_mismatches,
    COUNT(*) FILTER (WHERE a.product_revenue IS DISTINCT FROM i.product_revenue) AS product_revenue_mismatches,
    COUNT(*) FILTER (WHERE a.total_freight IS DISTINCT FROM i.total_freight) AS total_freight_mismatches,
    COUNT(*) FILTER (WHERE a.total_item_value IS DISTINCT FROM i.total_item_value) AS total_item_value_mismatches,
    COUNT(*) FILTER (WHERE a.payment_count IS DISTINCT FROM COALESCE(p.payment_count, 0)) AS payment_count_mismatches,
    COUNT(*) FILTER (WHERE a.total_payment_value IS DISTINCT FROM p.total_payment_value) AS total_payment_value_mismatches,
    COUNT(*) FILTER (WHERE a.review_count IS DISTINCT FROM COALESCE(r.review_count, 0)) AS review_count_mismatches,
    COUNT(*) FILTER (WHERE a.average_review_score IS DISTINCT FROM r.average_review_score) AS average_review_score_mismatches
FROM analytics.order_level a
LEFT JOIN src_items i ON a.order_id = i.order_id
LEFT JOIN src_payments p ON a.order_id = p.order_id
LEFT JOIN src_reviews r ON a.order_id = r.order_id;

-- 11. Independent customer matching validation against clean.customers
SELECT
    COUNT(*) FILTER (WHERE a.customer_unique_id IS DISTINCT FROM c.customer_unique_id) AS customer_unique_id_mismatches,
    COUNT(*) FILTER (WHERE a.customer_city IS DISTINCT FROM c.customer_city) AS customer_city_mismatches,
    COUNT(*) FILTER (WHERE a.customer_state IS DISTINCT FROM c.customer_state) AS customer_state_mismatches
FROM analytics.order_level a
LEFT JOIN clean.customers c ON a.customer_id = c.customer_id;

-- 12. Deterministic sample spot-check (multi-item or multi-payment orders, ordered by order_id)
SELECT
    a.order_id,
    a.customer_unique_id,
    a.order_status,
    a.item_count,
    a.product_revenue,
    a.total_freight,
    a.total_item_value,
    a.payment_count,
    a.total_payment_value,
    a.payment_types,
    a.max_payment_installments,
    a.review_count,
    a.average_review_score,
    (SELECT COUNT(*) FROM clean.order_items i WHERE i.order_id = a.order_id) AS src_item_rows,
    (SELECT COUNT(*) FROM clean.order_payments p WHERE p.order_id = a.order_id) AS src_payment_rows,
    (SELECT COUNT(*) FROM clean.order_reviews r WHERE r.order_id = a.order_id) AS src_review_rows
FROM analytics.order_level a
WHERE a.item_count > 1 OR a.payment_count > 1
ORDER BY a.order_id
LIMIT 3;
