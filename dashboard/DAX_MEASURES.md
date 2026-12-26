# Power BI DAX Measures Reference — `buyer-track`

Store all measures in a dedicated `_Measures` display table. Never mix `FactOrders` revenue and `FactOrderItems` revenue in the same visual calculation.

```dax
-- ============================================================================
-- ORDER-LEVEL MEASURES (Source: FactOrders)
-- ============================================================================

Delivered Product Revenue =
CALCULATE(
    SUM(FactOrders[product_revenue]),
    FactOrders[is_delivered] = TRUE()
)
-- Filter context: Respects DimDate and DimCustomer filters. Excludes non-delivered orders.

Delivered Freight =
CALCULATE(
    SUM(FactOrders[total_freight]),
    FactOrders[is_delivered] = TRUE()
)
-- Filter context: Delivered orders only.

Delivered Orders =
CALCULATE(
    DISTINCTCOUNT(FactOrders[order_id]),
    FactOrders[is_delivered] = TRUE()
)
-- Filter context: Counts unique delivered orders.

Average Order Value =
DIVIDE(
    [Delivered Product Revenue] + [Delivered Freight],
    [Delivered Orders]
)
-- Filter context: Total delivered item value (product + freight) divided by delivered orders.

Unique Purchasing Customers =
CALCULATE(
    DISTINCTCOUNT(FactOrders[customer_unique_id]),
    FactOrders[is_delivered] = TRUE()
)
-- Filter context: Distinct customers with at least one delivered order.

Average Review Score =
AVERAGE(FactOrders[average_review_score])
-- Filter context: Mean order-level review score among orders with non-NULL reviews.

-- ============================================================================
-- CUSTOMER-LEVEL MEASURES (Source: DimCustomer)
-- ============================================================================

Repeat Customers =
CALCULATE(
    DISTINCTCOUNT(DimCustomer[customer_unique_id]),
    DimCustomer[completed_purchase_orders] >= 2
)
-- Filter context: Customers with 2+ delivered purchases.

Purchasing Customers (Dim) =
CALCULATE(
    DISTINCTCOUNT(DimCustomer[customer_unique_id]),
    DimCustomer[completed_purchase_orders] >= 1
)
-- Filter context: Customers with 1+ delivered purchases.

Repeat Purchase Rate =
DIVIDE([Repeat Customers], [Purchasing Customers (Dim)])
-- Filter context: Format as Percentage (0.00%).

-- ============================================================================
-- ITEM & CATEGORY MEASURES (Source: FactOrderItems)
-- ============================================================================

Item Product Revenue =
SUM(FactOrderItems[item_price])
-- Filter context: Delivered order-item merchandise revenue (excludes freight).

Category Order Count =
DISTINCTCOUNT(FactOrderItems[order_id])
-- Filter context: Distinct delivered orders containing items from the selected category.

Avg Item Price =
AVERAGE(FactOrderItems[item_price])
-- Filter context: Average price per sold item row.

Category Revenue Share % =
DIVIDE(
    [Item Product Revenue],
    CALCULATE([Item Product Revenue], ALL(FactOrderItems[category_name]))
)
-- Filter context: Share of total delivered item revenue across all categories. Format as Percentage.
```
