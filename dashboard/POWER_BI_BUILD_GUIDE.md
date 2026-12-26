# Power BI Dashboard Build Guide — `buyer-track`

Three-page executive and analytical dashboard blueprint connected directly to the PostgreSQL `analytics` views.

---

## Page 1: Business Overview
- **Slicers:** Date Range (`DimDate[Date]`), Order Status (`FactOrders[order_status]`), Customer State (`DimCustomer[customer_state]`).
- **KPI Cards:** Total Delivered Product Revenue (BRL), Delivered Orders, Unique Purchasing Customers, Average Order Value (BRL).
- **Visuals:**
  - *Monthly Revenue Trend:* Line chart (`DimDate[Year-Month]` vs. `[Delivered Product Revenue]`).
  - *Monthly Order Trend:* Column chart (`DimDate[Year-Month]` vs. `[Delivered Orders]`).
  - *Delivery Performance:* Stacked bar or donut chart (`FactOrders[delivery_status]` — On-Time vs. Late).
  - *Review Score Distribution:* Clustered column chart (`FactOrders[average_review_score]` rounded vs. order count).

## Page 2: Customer Insights
- **Slicers:** Customer State (`DimCustomer[customer_state]`), RFM Segment (`DimCustomer[rfm_segment]`), Value Segment (`DimCustomer[customer_value_segment]`).
- **KPI Cards:** One-Time vs. Repeat Customer %, Repeat Purchase Rate.
- **Visuals:**
  - *Cohort Retention Heatmap:* Matrix (`cohort_month` rows, `cohort_index` columns, `[Retention Rate]` values with conditional color formatting; leave blank/unobserved months empty).
  - *RFM Segment Distribution:* Horizontal bar chart (`rfm_segment` vs. customer count, retaining `No Completed Purchase`).
  - *Customer Value Distribution:* Bar chart (`customer_value_segment` vs. customer count).
  - *Historical CLV by Segment:* Clustered bar chart (`customer_value_segment` excluding `No Completed Purchase` vs. Mean & Median Historical CLV in BRL).
  - *Purchase-Frequency Distribution:* Column chart (`completed_purchase_orders` vs. customer count).

## Page 3: Product Performance
- **Slicers:** Date Range (`DimDate[Date]`), Category (`FactOrderItems[category_name]`), Customer State (`DimCustomer[customer_state]`).
- **Visuals:**
  - *Top Categories by Revenue:* Horizontal bar chart (`category_name` vs. `[Item Product Revenue]`).
  - *Top Categories by Order Volume:* Horizontal bar chart (`category_name` vs. `[Category Order Count]`).
  - *Category Revenue Contribution:* 100% stacked bar or treemap (`category_name` vs. `[Category Revenue Share %]`).
  - *Average Item Price by Category:* Horizontal bar chart (`category_name` vs. `[Avg Item Price]`, filter min 50 items if desired).
  - *Category Performance Table:* Matrix/Table showing `Order Count`, `Item Revenue`, `Revenue Share %`, and `Avg Item Price`.

## Formatting & Interaction Standards
- Format all currency values as `R$ #,##0.00` or `BRL #,##0` (avoid excessive decimals on axis labels).
- Keep cross-filtering on; disable visual-level cross-highlighting into `FactCohortRetention` (disconnected table).
