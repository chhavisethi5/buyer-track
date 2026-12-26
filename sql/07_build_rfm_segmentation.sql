-- =============================================================================
-- File: sql/07_build_rfm_segmentation.sql
-- Project: buyer-track — Customer Behavior & Retention Analytics
-- Purpose: Build analytics.rfm_segmentation from analytics.customer_level.
-- Source:  analytics.customer_level ONLY (no other tables are modified).
-- =============================================================================
--
-- DESIGN NOTES & SCORING RULES
-- ----------------------------
-- 1. RFM Metrics:
--    - recency_days:   days_since_last_purchase (lower is better; fixed analysis_date).
--    - frequency:      completed_purchase_orders (higher is better).
--    - monetary_value: total_spend as NUMERIC(12,2) (higher is better).
--
-- 2. Scoring (tie-aware CUME_DIST() for R & M; business-defined bands for F):
--    - Eligible customers: completed_purchase_orders > 0, non-NULL recency_days,
--      and non-NULL monetary_value.
--    - Ineligible customers (0 completed purchases or NULL RFM metrics) are
--      retained with NULL scores, NULL rfm_score, and segment 'No Completed Purchase'.
--    - Recency & Monetary: CEIL(CUME_DIST() OVER (...) * 5)::integer maps each
--      value's cumulative distribution percentile (0, 1] into an integer 1..5.
--      Identical metric values ALWAYS receive the exact same score.
--    - Frequency (business-defined bands, since 97.0% of eligible customers have 1 order):
--        1 purchase      -> score 1 (90,557 customers)
--        2 purchases     -> score 2 ( 2,573 customers)
--        3 purchases     -> score 3 (   181 customers)
--        4-5 purchases   -> score 4 (    37 customers)
--        6+ purchases    -> score 5 (    10 customers)
--      This meaningfully separates one-time buyers from repeat buyers without
--      forcing equal-sized buckets.
--
-- 3. Customer Segments (mutually exclusive ordered CASE rules):
--    - No Completed Purchase:       Unscored (0 completed purchases or NULL metrics).
--    - Champions:                   R >= 4 AND F >= 4 AND M >= 4 (recent, frequent, top spenders).
--    - Cannot Lose Them:            R <= 2 AND F >= 4 AND M >= 4 (long-inactive high-F, high-M buyers).
--    - Loyal Customers:             R >= 3 AND F >= 4 (active/moderate-recency frequent buyers).
--    - Potential Loyalists:         R >= 4 AND F BETWEEN 2 AND 3 (recent repeat buyers with growth potential).
--    - New Customers:               R = 5  AND F = 1 (most recent first-time buyers).
--    - At Risk:                     R <= 2 AND F >= 3 (long-inactive customers with meaningful repeat purchasing).
--    - Customers Needing Attention: R = 3  AND F BETWEEN 2 AND 3 (cooling repeat buyers needing re-engagement).
--    - Hibernating:                 R <= 2 AND F <= 2 (long-inactive, low-frequency buyers).
--    - Others:                      All remaining scored combinations (e.g., R = 3-4 AND F = 1).
--
-- 4. Explicit transactional staging swap:
--    BEGIN -> build analytics.rfm_segmentation_staging -> drop previous table
--    -> rename staging to analytics.rfm_segmentation -> COMMIT.
-- =============================================================================

BEGIN;

DROP TABLE IF EXISTS analytics.rfm_segmentation_staging;

CREATE TABLE analytics.rfm_segmentation_staging AS
WITH base AS (
    SELECT
        customer_unique_id,
        analysis_date,
        days_since_last_purchase AS recency_days,
        completed_purchase_orders AS frequency,
        total_spend::numeric(12, 2) AS monetary_value,
        (
            completed_purchase_orders > 0
            AND days_since_last_purchase IS NOT NULL
            AND total_spend IS NOT NULL
        ) AS is_eligible
    FROM analytics.customer_level
),
scored AS (
    SELECT
        customer_unique_id,
        CEIL(CUME_DIST() OVER (ORDER BY recency_days DESC) * 5)::integer AS recency_score,
        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 2
            WHEN frequency = 3 THEN 3
            WHEN frequency BETWEEN 4 AND 5 THEN 4
            WHEN frequency >= 6 THEN 5
        END::integer AS frequency_score,
        CEIL(CUME_DIST() OVER (ORDER BY monetary_value ASC) * 5)::integer AS monetary_score
    FROM base
    WHERE is_eligible
)
SELECT
    b.customer_unique_id,
    b.analysis_date,
    b.recency_days,
    b.frequency,
    b.monetary_value,
    s.recency_score,
    s.frequency_score,
    s.monetary_score,
    CASE
        WHEN s.recency_score IS NOT NULL
            THEN s.recency_score::text || s.frequency_score::text || s.monetary_score::text
        ELSE NULL
    END AS rfm_score,
    CASE
        WHEN s.recency_score IS NULL THEN 'No Completed Purchase'
        WHEN s.recency_score >= 4 AND s.frequency_score >= 4 AND s.monetary_score >= 4 THEN 'Champions'
        WHEN s.recency_score <= 2 AND s.frequency_score >= 4 AND s.monetary_score >= 4 THEN 'Cannot Lose Them'
        WHEN s.recency_score >= 3 AND s.frequency_score >= 4 THEN 'Loyal Customers'
        WHEN s.recency_score >= 4 AND s.frequency_score BETWEEN 2 AND 3 THEN 'Potential Loyalists'
        WHEN s.recency_score = 5  AND s.frequency_score = 1 THEN 'New Customers'
        WHEN s.recency_score <= 2 AND s.frequency_score >= 3 THEN 'At Risk'
        WHEN s.recency_score = 3  AND s.frequency_score BETWEEN 2 AND 3 THEN 'Customers Needing Attention'
        WHEN s.recency_score <= 2 AND s.frequency_score <= 2 THEN 'Hibernating'
        ELSE 'Others'
    END AS customer_segment
FROM base b
LEFT JOIN scored s
    ON b.customer_unique_id = s.customer_unique_id;

DROP TABLE IF EXISTS analytics.rfm_segmentation;

ALTER TABLE analytics.rfm_segmentation_staging
    RENAME TO rfm_segmentation;

COMMIT;
