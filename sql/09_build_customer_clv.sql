-- =============================================================================
-- File: sql/09_build_customer_clv.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Build analytics.customer_clv (historical customer lifetime value).
-- Source:  analytics.customer_level ONLY (no existing tables are modified).
-- =============================================================================
--
-- DESIGN NOTES & METRIC DEFINITIONS
-- ---------------------------------
-- IMPORTANT: HISTORICAL CLV vs. PREDICTIVE CLV
-- This table computes HISTORICAL CLV (observed past spend from completed,
-- delivered orders). It does NOT estimate future/predictive CLV, churn
-- probability, discount rates, or acquisition costs.
--
-- 1. Core metrics:
--    - completed_purchase_orders: Copied from analytics.customer_level.
--    - total_product_revenue:     Copied from analytics.customer_level (NUMERIC(12,2)).
--    - total_freight:             Copied from analytics.customer_level (NUMERIC(12,2)).
--    - historical_clv:            total_spend from analytics.customer_level
--                                 (product revenue + freight on delivered orders).
--                                 NULL is preserved where spending is unavailable.
--    - average_order_value:       Copied directly from analytics.customer_level
--                                 (consistent orders_with_item_data denominator).
--
-- 2. Customer age & purchase frequency:
--    - customer_lifetime_days:       Days between first and last delivered purchase.
--                                    0 for single-purchase / same-day buyers.
--    - customer_age_months:          customer_lifetime_days / 30.4375 as NUMERIC(10,2).
--                                    0.00 when customer_lifetime_days = 0; NULL when
--                                    customer_lifetime_days IS NULL.
--    - purchase_frequency_per_month: completed_purchase_orders / customer_age_months
--                                    as NUMERIC(10,4), ONLY when customer_age_months > 0.
--                                    Returns NULL for zero-month lifetimes and unscored
--                                    customers to avoid division by zero and misleading
--                                    infinite/inflated monthly rates.
--
-- 3. Customer Value Segments (tie-aware CUME_DIST() terciles on historical_clv):
--    - Eligible customers: completed_purchase_orders > 0 AND historical_clv IS NOT NULL.
--    - Tie-aware rule: CUME_DIST() OVER (ORDER BY historical_clv ASC) ensures identical
--      historical_clv values always receive the exact same segment (no arbitrary
--      tie-breaking). Segment sizes may differ slightly from 33.3% because of ties.
--        - High Value:            clv_pct > 0.6667 (top third of spending)
--        - Medium Value:          clv_pct > 0.3333 AND <= 0.6667 (middle third)
--        - Low Value:             clv_pct <= 0.3333 (bottom third)
--        - No Completed Purchase: 0 completed purchases or NULL historical_clv.
--
-- 4. Explicit transactional staging swap:
--    BEGIN -> build analytics.customer_clv_staging -> drop previous table
--    -> rename staging to analytics.customer_clv -> COMMIT.
-- =============================================================================

BEGIN;

DROP TABLE IF EXISTS analytics.customer_clv_staging;

CREATE TABLE analytics.customer_clv_staging AS
WITH base AS (
    SELECT
        customer_unique_id,
        analysis_date,
        completed_purchase_orders,
        total_product_revenue::numeric(12, 2) AS total_product_revenue,
        total_freight::numeric(12, 2) AS total_freight,
        total_spend::numeric(12, 2) AS historical_clv,
        average_order_value::numeric(12, 2) AS average_order_value,
        customer_lifetime_days,
        (customer_lifetime_days / 30.4375)::numeric(10, 2) AS customer_age_months,
        (
            completed_purchase_orders > 0
            AND total_spend IS NOT NULL
        ) AS is_eligible
    FROM analytics.customer_level
),
ranked AS (
    SELECT
        customer_unique_id,
        CUME_DIST() OVER (ORDER BY historical_clv ASC) AS clv_cume_dist
    FROM base
    WHERE is_eligible
)
SELECT
    b.customer_unique_id,
    b.analysis_date,
    b.completed_purchase_orders,
    b.total_product_revenue,
    b.total_freight,
    b.historical_clv,
    b.average_order_value,
    b.customer_lifetime_days,
    b.customer_age_months,
    CASE
        WHEN b.customer_age_months > 0
            THEN (b.completed_purchase_orders::numeric / b.customer_age_months)::numeric(10, 4)
        ELSE NULL
    END AS purchase_frequency_per_month,
    CASE
        WHEN NOT b.is_eligible THEN 'No Completed Purchase'
        WHEN r.clv_cume_dist > (2.0 / 3.0) THEN 'High Value'
        WHEN r.clv_cume_dist > (1.0 / 3.0) THEN 'Medium Value'
        ELSE 'Low Value'
    END AS customer_value_segment
FROM base b
LEFT JOIN ranked r
    ON b.customer_unique_id = r.customer_unique_id;

DROP TABLE IF EXISTS analytics.customer_clv;

ALTER TABLE analytics.customer_clv_staging
    RENAME TO customer_clv;

COMMIT;

