-- =============================================================================
-- File: sql/03_build_customer_level.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Build analytics.customer_level with exactly one row per customer_unique_id.
-- Source:  analytics.order_level ONLY (raw, clean, and order_level are never modified).
-- =============================================================================
--
-- DESIGN NOTES & METRIC DEFINITIONS
-- ---------------------------------
-- 1. Customer identity:
--    Each customer is uniquely identified by customer_unique_id (NOT customer_id).
--
-- 2. Customer location resolution:
--    In analytics.order_level, 122 customers have multiple customer_city values
--    and 39 have multiple customer_state values across orders. To ensure one
--    deterministic location per customer, customer_city and customer_state are
--    taken from the customer's most recent order
--    (ORDER BY order_purchase_timestamp DESC NULLS LAST, order_id DESC).
--
-- 3. Order status breakdown (every order accounted for, including NULL/unexpected):
--    - total_orders:              Count of all orders for the customer.
--    - delivered_orders:          order_status = 'delivered'.
--    - canceled_orders:           order_status = 'canceled'.
--    - unavailable_orders:        order_status = 'unavailable'.
--    - other_status_orders:       Known in-progress statuses: 'shipped', 'invoiced',
--                                 'processing', 'created', 'approved'.
--    - unknown_status_orders:     NULL or any unexpected status outside the 8 known values.
--    - non_canceled_orders:       All orders excluding 'canceled' and 'unavailable'
--                                 (COALESCE(order_status, '') NOT IN ('canceled', 'unavailable')).
--    - completed_purchase_orders: Completed purchases only (order_status = 'delivered').
--    Customers with 0 completed purchases are preserved in the table.
--
-- 4. Completed-purchase basis:
--    The following metrics are calculated strictly on completed purchases
--    (order_status = 'delivered') to avoid counting unfulfilled or canceled orders:
--    - first_purchase_date / last_purchase_date (non-NULL purchase timestamps)
--    - customer_lifetime_days = last_purchase_date - first_purchase_date
--    - total_product_revenue, total_freight, total_spend (NUMERIC(12,2))
--    - orders_with_item_data, average_order_value (NUMERIC(12,2))
--    - total_items_purchased, total_reviews, average_review_score (NUMERIC(4,2))
--    - days_since_last_purchase = analysis_date - last_purchase_date
--    non_canceled_orders is retained alongside completed_purchase_orders for comparison.
--
-- 5. Average Order Value (AOV):
--    - orders_with_item_data: Count of delivered orders where BOTH product_revenue
--                             and total_freight are non-NULL.
--    - average_order_value:   total_spend / NULLIF(orders_with_item_data, 0).
--                             Using orders_with_item_data as the denominator prevents
--                             understating AOV when delivered orders lack item records.
--                             Returns NULL when orders_with_item_data = 0 or total_spend IS NULL.
--
-- 6. Fixed analysis date:
--    - analysis_date: Dataset-wide MAX(order_purchase_timestamp)::date (never CURRENT_DATE).
--
-- 7. Engagement metrics (completed purchases only):
--    - total_items_purchased: SUM(item_count) across delivered orders (0 if none).
--    - total_reviews:         SUM(review_count) across delivered orders (0 if none).
--    - average_review_score:  Review-count-weighted average across delivered orders:
--                             SUM(average_review_score * review_count)
--                             / NULLIF(SUM(review_count), 0), cast to NUMERIC(4,2).
--                             NULL if total_reviews = 0.
--
-- 8. Explicit transactional staging swap:
--    BEGIN -> build analytics.customer_level_staging -> drop previous final table
--    -> rename staging to analytics.customer_level -> COMMIT.
--    Any failure rolls back the entire transaction, leaving the previous table intact.
-- =============================================================================

BEGIN;

DROP TABLE IF EXISTS analytics.customer_level_staging;

CREATE TABLE analytics.customer_level_staging AS
WITH dataset_bounds AS (
    SELECT MAX(order_purchase_timestamp)::date AS analysis_date
    FROM analytics.order_level
),
latest_location AS (
    SELECT
        customer_unique_id,
        customer_city,
        customer_state
    FROM (
        SELECT
            customer_unique_id,
            customer_city,
            customer_state,
            ROW_NUMBER() OVER (
                PARTITION BY customer_unique_id
                ORDER BY order_purchase_timestamp DESC NULLS LAST, order_id DESC
            ) AS rn
        FROM analytics.order_level
    ) ranked
    WHERE rn = 1
),
orders_flagged AS (
    SELECT
        *,
        (COALESCE(order_status, '') NOT IN ('canceled', 'unavailable')) AS is_non_canceled,
        (order_status = 'delivered') AS is_completed
    FROM analytics.order_level
),
customer_agg AS (
    SELECT
        customer_unique_id,

        -- Order status breakdown
        COUNT(*)::bigint AS total_orders,
        COUNT(*) FILTER (WHERE order_status = 'delivered')::bigint AS delivered_orders,
        COUNT(*) FILTER (WHERE order_status = 'canceled')::bigint AS canceled_orders,
        COUNT(*) FILTER (WHERE order_status = 'unavailable')::bigint AS unavailable_orders,
        COUNT(*) FILTER (
            WHERE order_status IN ('shipped', 'invoiced', 'processing', 'created', 'approved')
        )::bigint AS other_status_orders,
        COUNT(*) FILTER (
            WHERE order_status IS NULL
               OR order_status NOT IN (
                   'delivered', 'canceled', 'unavailable',
                   'shipped', 'invoiced', 'processing', 'created', 'approved'
               )
        )::bigint AS unknown_status_orders,

        -- Distinct order concepts
        COUNT(*) FILTER (WHERE is_non_canceled)::bigint AS non_canceled_orders,
        COUNT(*) FILTER (WHERE is_completed)::bigint AS completed_purchase_orders,
        COUNT(*) FILTER (
            WHERE is_completed AND product_revenue IS NOT NULL AND total_freight IS NOT NULL
        )::bigint AS orders_with_item_data,

        -- Purchase dates (completed purchases with non-NULL timestamps)
        MIN(order_purchase_timestamp::date)
            FILTER (WHERE is_completed AND order_purchase_timestamp IS NOT NULL) AS first_purchase_date,
        MAX(order_purchase_timestamp::date)
            FILTER (WHERE is_completed AND order_purchase_timestamp IS NOT NULL) AS last_purchase_date,

        -- Spending (completed purchases only; NULL preserved if no item data)
        SUM(product_revenue)
            FILTER (WHERE is_completed)::numeric(12, 2) AS total_product_revenue,
        SUM(total_freight)
            FILTER (WHERE is_completed)::numeric(12, 2) AS total_freight,

        -- Engagement (completed purchases only)
        COALESCE(SUM(item_count) FILTER (WHERE is_completed), 0)::bigint AS total_items_purchased,
        COALESCE(SUM(review_count) FILTER (WHERE is_completed), 0)::bigint AS total_reviews,
        (
            SUM(average_review_score * review_count)
                FILTER (WHERE is_completed AND review_count > 0)
            / NULLIF(
                SUM(review_count)
                    FILTER (WHERE is_completed AND review_count > 0),
                0
            )
        )::numeric(4, 2) AS average_review_score
    FROM orders_flagged
    GROUP BY customer_unique_id
)
SELECT
    a.customer_unique_id,
    l.customer_city,
    l.customer_state,

    a.total_orders,
    a.delivered_orders,
    a.canceled_orders,
    a.unavailable_orders,
    a.other_status_orders,
    a.unknown_status_orders,
    a.non_canceled_orders,
    a.completed_purchase_orders,
    a.orders_with_item_data,

    a.first_purchase_date,
    a.last_purchase_date,
    (a.last_purchase_date - a.first_purchase_date)::integer AS customer_lifetime_days,

    a.total_product_revenue,
    a.total_freight,
    (a.total_product_revenue + a.total_freight)::numeric(12, 2) AS total_spend,
    (
        (a.total_product_revenue + a.total_freight)
        / NULLIF(a.orders_with_item_data, 0)
    )::numeric(12, 2) AS average_order_value,

    a.total_items_purchased,
    a.average_review_score,
    a.total_reviews,

    b.analysis_date,
    (b.analysis_date - a.last_purchase_date)::integer AS days_since_last_purchase
FROM customer_agg a
JOIN latest_location l
    ON a.customer_unique_id = l.customer_unique_id
CROSS JOIN dataset_bounds b;

DROP TABLE IF EXISTS analytics.customer_level;

ALTER TABLE analytics.customer_level_staging
    RENAME TO customer_level;

COMMIT;
