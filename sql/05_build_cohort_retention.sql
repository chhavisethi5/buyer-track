-- =============================================================================
-- File: sql/05_build_cohort_retention.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Build analytics.cohort_retention (monthly customer cohort retention).
-- Source:  analytics.order_level ONLY (no existing tables are modified).
-- =============================================================================
--
-- DESIGN NOTES & METRIC DEFINITIONS
-- ---------------------------------
-- 1. Scope & identity:
--    - Only completed purchases (order_status = 'delivered') with non-NULL
--      order_purchase_timestamp are included.
--    - Customers are uniquely identified by customer_unique_id.
--
-- 2. Cohort & activity definitions:
--    - cohort_month:     First calendar month in which the customer had a
--                        delivered purchase (DATE_TRUNC('month', ...)::date).
--    - activity_month:   Calendar month in which the customer had at least one
--                        delivered purchase (DATE_TRUNC('month', ...)::date).
--    - cohort_index:     Integer number of calendar months between cohort_month
--                        and activity_month (0 = acquisition/cohort month).
--    - Each customer is counted at most once per (cohort_month, activity_month).
--
-- 3. Retention metrics:
--    - cohort_size:      Total distinct customers in cohort_month.
--    - active_customers: Distinct customers from cohort_month active in activity_month.
--    - retention_rate:   active_customers / cohort_size, cast to NUMERIC(6,4)
--                        (e.g., 1.0000 = 100.00%).
--
-- 4. Observation window:
--    - Only observed activity months up to the maximum delivered purchase month
--      are included. Future unobserved periods are NOT filled with zeros.
--
-- 5. Explicit transactional staging swap:
--    BEGIN -> build analytics.cohort_retention_staging -> drop previous table
--    -> rename staging to analytics.cohort_retention -> COMMIT.
-- =============================================================================

BEGIN;

DROP TABLE IF EXISTS analytics.cohort_retention_staging;

CREATE TABLE analytics.cohort_retention_staging AS
WITH delivered_orders AS (
    SELECT
        customer_unique_id,
        DATE_TRUNC('month', order_purchase_timestamp)::date AS activity_month
    FROM analytics.order_level
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp IS NOT NULL
),
customer_cohorts AS (
    SELECT
        customer_unique_id,
        MIN(activity_month) AS cohort_month
    FROM delivered_orders
    GROUP BY customer_unique_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*)::bigint AS cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
),
customer_activity AS (
    SELECT DISTINCT
        c.cohort_month,
        d.activity_month,
        c.customer_unique_id
    FROM delivered_orders d
    JOIN customer_cohorts c
        ON d.customer_unique_id = c.customer_unique_id
),
cohort_activity_agg AS (
    SELECT
        cohort_month,
        activity_month,
        (
            (EXTRACT(YEAR FROM activity_month)::integer - EXTRACT(YEAR FROM cohort_month)::integer) * 12
            + (EXTRACT(MONTH FROM activity_month)::integer - EXTRACT(MONTH FROM cohort_month)::integer)
        ) AS cohort_index,
        COUNT(*)::bigint AS active_customers
    FROM customer_activity
    GROUP BY cohort_month, activity_month
)
SELECT
    a.cohort_month,
    a.activity_month,
    a.cohort_index,
    s.cohort_size,
    a.active_customers,
    (a.active_customers::numeric / NULLIF(s.cohort_size, 0))::numeric(6, 4) AS retention_rate
FROM cohort_activity_agg a
JOIN cohort_sizes s
    ON a.cohort_month = s.cohort_month
ORDER BY a.cohort_month, a.cohort_index;

DROP TABLE IF EXISTS analytics.cohort_retention;

ALTER TABLE analytics.cohort_retention_staging
    RENAME TO cohort_retention;

COMMIT;
