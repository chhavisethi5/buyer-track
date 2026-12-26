# Power BI Data Model — `buyer-track`

## Source Views (PostgreSQL `analytics` Schema)

| Power BI Table | PostgreSQL View | Grain | Primary Key |
|---|---|---|---|
| `DimCustomer` | `analytics.vw_dim_customer` | 1 row per customer | `customer_unique_id` |
| `FactOrders` | `analytics.vw_fact_orders` | 1 row per order | `order_id` |
| `FactOrderItems` | `analytics.vw_fact_order_items` | 1 row per delivered order item | `(order_id, order_item_id)` |
| `FactCohortRetention` | `analytics.vw_fact_cohort_retention` | 1 row per cohort & activity month | `(cohort_month, activity_month)` |
| `DimDate` | *(Create in Power BI / DAX)* | 1 row per calendar day | `Date` |

## Recommended Relationships (One-to-Many, Single-Direction)

- `DimCustomer[customer_unique_id]` (1) → (*) `FactOrders[customer_unique_id]`
- `DimCustomer[customer_unique_id]` (1) → (*) `FactOrderItems[customer_unique_id]`
- `DimDate[Date]` (1) → (*) `FactOrders[order_purchase_date]`
- `DimDate[Date]` (1) → (*) `FactOrderItems[order_purchase_date]`

### Disconnected Tables
- `FactCohortRetention` should remain **disconnected** so its pre-aggregated cohort ratios are never distorted by order-level or customer-level filters.

## Avoiding Revenue Double-Counting & Many-to-Many Joins
- **Never** join `FactOrders` directly to `FactOrderItems` in a bi-directional or many-to-many relationship.
- Order-level KPIs (delivered orders, AOV, payment metrics, review score, delivery performance) come strictly from `FactOrders`.
- Category and product-level metrics (category revenue, category revenue share, average item price) come strictly from `FactOrderItems`.
- Customer segmentation, RFM, and historical CLV come strictly from `DimCustomer`.
