-- =============================================================================
-- File: sql/11_build_powerbi_views.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Create read-only Power BI reporting views in the analytics schema.
-- Note:    Uses VIEWs only; no existing analytics, clean, or raw tables are modified.
-- =============================================================================

-- A. Fact Orders (one row per order_id)
CREATE OR REPLACE VIEW analytics.vw_fact_orders AS
SELECT
    o.order_id,
    o.customer_unique_id,
    o.order_status,
    (o.order_status = 'delivered') AS is_delivered,
    o.order_purchase_timestamp,
    o.order_purchase_timestamp::date AS order_purchase_date,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
         AND o.order_estimated_delivery_date IS NOT NULL
            THEN CASE
                WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                    THEN 'Late'
                ELSE 'On-Time'
            END
        ELSE NULL
    END AS delivery_status,
    o.item_count,
    o.product_revenue,
    o.total_freight,
    o.total_item_value,
    o.total_payment_value,
    o.payment_count,
    o.payment_types,
    o.max_payment_installments,
    o.review_count,
    o.average_review_score
FROM analytics.order_level o;

-- B. Fact Order Items (one row per delivered order_id + order_item_id)
CREATE OR REPLACE VIEW analytics.vw_fact_order_items AS
SELECT
    i.order_id,
    i.order_item_id,
    o.customer_unique_id,
    i.product_id,
    i.seller_id,
    COALESCE(t.product_category_name_english, p.product_category_name, 'Unknown') AS category_name,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_purchase_timestamp::date AS order_purchase_date,
    i.price::numeric(12, 2) AS item_price,
    i.freight_value::numeric(12, 2) AS item_freight
FROM clean.order_items i
JOIN analytics.order_level o
    ON i.order_id = o.order_id
LEFT JOIN clean.products p
    ON i.product_id = p.product_id
LEFT JOIN clean.product_category_name_translation t
    ON p.product_category_name = t.product_category_name
WHERE o.order_status = 'delivered';

-- C. Dim Customer (one row per customer_unique_id)
CREATE OR REPLACE VIEW analytics.vw_dim_customer AS
SELECT
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    c.total_orders,
    c.delivered_orders,
    c.canceled_orders,
    c.unavailable_orders,
    c.other_status_orders,
    c.non_canceled_orders,
    c.completed_purchase_orders,
    c.orders_with_item_data,
    c.first_purchase_date,
    c.last_purchase_date,
    c.customer_lifetime_days,
    c.total_product_revenue,
    c.total_freight,
    c.total_spend,
    c.average_order_value,
    c.total_items_purchased,
    c.total_reviews,
    c.average_review_score,
    c.analysis_date,
    c.days_since_last_purchase,
    r.recency_score,
    r.frequency_score,
    r.monetary_score,
    r.rfm_score,
    r.customer_segment AS rfm_segment,
    v.customer_age_months,
    v.purchase_frequency_per_month,
    v.historical_clv,
    v.customer_value_segment
FROM analytics.customer_level c
JOIN analytics.rfm_segmentation r
    ON c.customer_unique_id = r.customer_unique_id
JOIN analytics.customer_clv v
    ON c.customer_unique_id = v.customer_unique_id;

-- D. Fact Cohort Retention (disconnected reporting table)
CREATE OR REPLACE VIEW analytics.vw_fact_cohort_retention AS
SELECT
    cohort_month,
    activity_month,
    cohort_index,
    cohort_size,
    active_customers,
    retention_rate
FROM analytics.cohort_retention;
