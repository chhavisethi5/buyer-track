-- =============================================================================
-- File: sql/01_build_order_level.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Build analytics.order_level with exactly one row per order_id.
-- Source:  clean schema only (raw and clean schemas are never modified).
-- =============================================================================
--
-- DESIGN NOTES
-- ------------
-- 1. Why child tables are aggregated before joining:
--    clean.order_items, clean.order_payments, and clean.order_reviews all have
--    one-to-many relationships with clean.orders. Joining them directly would
--    multiply rows (Cartesian fan-out) and inflate revenue, freight, payment,
--    and review totals. Each child table is aggregated to order_id in a CTE
--    before LEFT JOINing to clean.orders.
--
-- 2. Metric definitions:
--    - item_count:               Number of order-item rows in clean.order_items for the order
--                                (0 if none). Note: this is NOT the count of distinct products;
--                                an order with two units/rows of the same product counts as 2.
--    - product_revenue:          SUM(price) cast to NUMERIC(12,2); NULL if no item rows.
--                                Measures item merchandise value only (excludes freight).
--    - total_freight:            SUM(freight_value) cast to NUMERIC(12,2); NULL if no item rows.
--                                Measures shipping/freight charges only (excludes product price).
--    - total_item_value:         product_revenue + total_freight as NUMERIC(12,2); NULL if no item rows.
--                                Measures total billed item + freight value from order_items.
--    - total_payment_value:      SUM(payment_value) cast to NUMERIC(12,2); NULL if no payment rows.
--                                Measures actual recorded payments from order_payments (may differ
--                                from total_item_value due to vouchers, discounts, rounding, or timing).
--    - payment_count:            Number of payment rows for the order (0 if none).
--    - payment_types:            Sorted, comma-separated distinct payment_type values; NULL if none.
--    - max_payment_installments: MAX(payment_installments) for the order; NULL if none.
--    - review_count:             Number of review rows for the order (0 if none).
--    - average_review_score:     AVG(review_score) cast to NUMERIC(4,2); NULL if no review rows.
--
-- 3. Safer table rebuild (staging swap):
--    The query builds analytics.order_level_staging first inside a transaction.
--    The existing analytics.order_level is dropped and replaced via RENAME only
--    after the staging table build succeeds, preventing partial/empty tables.
--
-- 3. Handling missing child-table records:
--    - All orders from clean.orders are preserved via LEFT JOIN (including
--      canceled, unavailable, and orders with missing delivery dates).
--    - Count columns (item_count, payment_count, review_count) use COALESCE to 0
--      because zero matching child rows is genuinely a count of zero.
--    - Monetary amounts, payment_types, max_payment_installments, and
--      average_review_score remain NULL when no child records exist so they
--      stay distinguishable from true zero values (e.g., 0.00 voucher payments).
--
-- 4. Assumptions & limitations:
--    - customer_unique_id is retained as the true customer identifier for
--      future repeat-purchase and retention analysis.
--    - Repeated review_id / order_id rows in clean.order_reviews are preserved
--      and reflected in review_count and average_review_score without deletion.
--    - order_items.shipping_limit_date is stored as TEXT in clean and is not
--      required in this table.
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS analytics;

DROP TABLE IF EXISTS analytics.order_level_staging;

CREATE TABLE analytics.order_level_staging AS
WITH items_agg AS (
    SELECT
        order_id,
        COUNT(*)::bigint AS item_count,
        SUM(price::numeric(12, 2))::numeric(12, 2) AS product_revenue,
        SUM(freight_value::numeric(12, 2))::numeric(12, 2) AS total_freight,
        (
            SUM(price::numeric(12, 2))
            + SUM(freight_value::numeric(12, 2))
        )::numeric(12, 2) AS total_item_value
    FROM clean.order_items
    GROUP BY order_id
),
payments_agg AS (
    SELECT
        order_id,
        SUM(payment_value::numeric(12, 2))::numeric(12, 2) AS total_payment_value,
        COUNT(*)::bigint AS payment_count,
        STRING_AGG(DISTINCT payment_type, ', ' ORDER BY payment_type) AS payment_types,
        MAX(payment_installments)::bigint AS max_payment_installments
    FROM clean.order_payments
    GROUP BY order_id
),
reviews_agg AS (
    SELECT
        order_id,
        COUNT(*)::bigint AS review_count,
        AVG(review_score)::numeric(4, 2) AS average_review_score
    FROM clean.order_reviews
    GROUP BY order_id
)
SELECT
    -- Order details
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,

    -- Customer details
    c.customer_city,
    c.customer_state,

    -- Item metrics
    COALESCE(i.item_count, 0)::bigint AS item_count,
    i.product_revenue,
    i.total_freight,
    i.total_item_value,

    -- Payment metrics
    p.total_payment_value,
    COALESCE(p.payment_count, 0)::bigint AS payment_count,
    p.payment_types,
    p.max_payment_installments,

    -- Review metrics
    COALESCE(r.review_count, 0)::bigint AS review_count,
    r.average_review_score
FROM clean.orders o
LEFT JOIN clean.customers c
    ON o.customer_id = c.customer_id
LEFT JOIN items_agg i
    ON o.order_id = i.order_id
LEFT JOIN payments_agg p
    ON o.order_id = p.order_id
LEFT JOIN reviews_agg r
    ON o.order_id = r.order_id;

DROP TABLE IF EXISTS analytics.order_level;

ALTER TABLE analytics.order_level_staging
    RENAME TO order_level;
