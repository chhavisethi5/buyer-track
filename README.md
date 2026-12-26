# buyer-track — Customer Behavior & Retention Analytics

An end-to-end data analytics portfolio project analyzing customer purchasing behavior, repeat purchase retention, RFM segmentation, historical Customer Lifetime Value (CLV), product category performance, and delivery satisfaction using the **Olist Brazilian E-Commerce Public Dataset**.

**Tech Stack:** PostgreSQL · Python · Pandas · NumPy · SciPy · Matplotlib · Seaborn · Power BI

---

## Project Overview & Business Problem

E-commerce marketplaces often focus on customer acquisition while overlooking post-purchase retention and fulfillment quality.

Using real transactional data covering September 2016 through August 2018, **buyer-track** investigates the following business questions:

1. How many customers return for a second purchase, and how does retention evolve across monthly cohorts?
2. Which customer segments contribute most to historical customer spending?
3. Which product categories lead in revenue, order volume, and average item price?
4. Are late deliveries associated with lower customer review scores?
5. Do repeat customers have a different average order value (AOV) compared with one-time customers?

---

## Objectives

- Build a reproducible PostgreSQL analytics workflow using `raw`, `clean`, and `analytics` schemas.
- Handle one-to-many relationships by aggregating child tables before joining, preventing join fan-out and inflated metrics.
- Perform monthly cohort retention analysis, RFM segmentation, and historical CLV analysis.
- Conduct statistical hypothesis testing using non-parametric tests, effect sizes, bootstrapped confidence intervals, and multiple-testing correction.
- Develop an interactive Power BI dashboard backed by PostgreSQL reporting views.
- Translate analytical findings into actionable business recommendations.

---

## Tech Stack

| Category              | Tools & Technologies                                                                                  |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| Database              | PostgreSQL                                                                                            |
| SQL                   | CTEs, joins, aggregations, window functions, `CUME_DIST()`, explicit transactions, validation queries |
| Programming           | Python                                                                                                |
| Data Analysis         | Pandas, NumPy, SciPy                                                                                  |
| Visualization         | Matplotlib, Seaborn                                                                                   |
| Database Connectivity | SQLAlchemy, psycopg2, python-dotenv                                                                   |
| Notebooks             | Jupyter                                                                                               |
| Business Intelligence | Power BI Desktop, DAX                                                                                 |
| Version Control       | Git, GitHub                                                                                           |

---

## Dataset Source

**Source:** [Brazilian E-Commerce Public Dataset by Olist — Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

The project uses eight CSV files from the original dataset. The geolocation dataset was intentionally excluded because it was not required for the core analysis.

| Dataset                                 |    Rows |
| --------------------------------------- | ------: |
| `olist_customers_dataset.csv`           |  99,441 |
| `olist_orders_dataset.csv`              |  99,441 |
| `olist_order_items_dataset.csv`         | 112,650 |
| `olist_order_payments_dataset.csv`      | 103,886 |
| `olist_order_reviews_dataset.csv`       |  99,224 |
| `olist_products_dataset.csv`            |  32,951 |
| `olist_sellers_dataset.csv`             |   3,095 |
| `product_category_name_translation.csv` |      71 |

Raw CSV files and database credentials are excluded from Git tracking.

---

## Repository Structure

```text
buyer-track/
│
├── dashboard/
│   ├── Customer Behavior Project.pbix
│   ├── DAX_MEASURES.md
│   ├── POWER_BI_BUILD_GUIDE.md
│   └── POWER_BI_DATA_MODEL.md
│
├── data/
│   ├── analysis/
│   ├── cleaned/
│   └── raw/                  # Local Olist CSV files (gitignored)
│
├── notebooks/
│   ├── 01_data_understanding.ipynb
│   ├── 02_data_cleaning.ipynb
│   ├── 03_statistical_analysis.ipynb
│   └── 04_customer_behavior_analysis.ipynb
│
├── reports/
│   └── business_insights_and_recommendations.md
│
├── sql/
│   ├── 01_build_order_level.sql
│   ├── 02_validate_order_level.sql
│   ├── 03_build_customer_level.sql
│   ├── 04_validate_customer_level.sql
│   ├── 05_build_cohort_retention.sql
│   ├── 06_validate_cohort_retention.sql
│   ├── 07_build_rfm_segmentation.sql
│   ├── 08_validate_rfm_segmentation.sql
│   ├── 09_build_customer_clv.sql
│   ├── 10_validate_customer_clv.sql
│   ├── 11_build_powerbi_views.sql
│   └── 11_validate_powerbi_views.sql
│
├── visualizations/
│   ├── 01_monthly_sales_trends.png
│   ├── 02_monthly_aov_trend.png
│   ├── 03_top_categories_revenue.png
│   ├── 04_frequency_customer_vs_spend.png
│   ├── 05_cohort_retention_heatmap.png
│   ├── 06_rfm_segment_counts.png
│   ├── 07_clv_mean_vs_median.png
│   └── 08_review_score_by_delivery.png
│
├── .gitignore
├── README.md
└── requirements.txt
```

---

## End-to-End Workflow

### 1. Data Understanding

**Notebook:** `notebooks/01_data_understanding.ipynb`

- Profiled dataset shapes, data types, missing values, and duplicates.
- Checked primary-key uniqueness and referential integrity.
- Investigated repeated review IDs and customer identifiers.
- Identified `customer_unique_id` as the appropriate identifier for customer-level retention and purchasing analysis.

### 2. Data Cleaning & Type Conversion

**Notebook:** `notebooks/02_data_cleaning.ipynb`

- Read source tables from the PostgreSQL `raw` schema.
- Converted date, integer, and numeric columns to appropriate data types.
- Preserved ZIP codes and identifiers as text to avoid losing leading zeros.
- Investigated missing values and validated numeric ranges.
- Loaded cleaned tables into the `clean` schema.

### 3. Analytical SQL Warehouse

**Scripts:** `sql/01` through `sql/10`

Built and validated the following analytical tables:

| Analytical Table             | Description                            |   Rows |
| ---------------------------- | -------------------------------------- | -----: |
| `analytics.order_level`      | One row per order                      | 99,441 |
| `analytics.customer_level`   | One row per unique customer            | 96,096 |
| `analytics.cohort_retention` | Observed cohort-month activity         |    219 |
| `analytics.rfm_segmentation` | Customer-level RFM scores and segments | 96,096 |
| `analytics.customer_clv`     | Customer-level historical CLV metrics  | 96,096 |

One-to-many child tables, including order items, payments, and reviews, were aggregated before joining to avoid duplicate counting and inflated revenue.

Validation scripts were created alongside the analytical build scripts to check row counts, uniqueness, missing keys, metric reconciliation, and other data-quality conditions.

### 4. Statistical Analysis

**Notebook:** `notebooks/03_statistical_analysis.ipynb`

Two business hypotheses were investigated:

- Delivery delays versus customer review scores.
- Repeat customers versus one-time customers' average order value.

Methods used:

- Two-sided Mann–Whitney U tests.
- Cliff's delta effect sizes.
- Bootstrapped 95% confidence intervals.
- Benjamini–Hochberg multiple-testing correction.
- Significance level: `α = 0.05`.
- Random seed: `42`.

### 5. Exploratory Data Analysis & Visualizations

**Notebook:** `notebooks/04_customer_behavior_analysis.ipynb`

Created eight visualizations covering:

- Monthly sales trends.
- Monthly average order value.
- Top product categories by revenue.
- Customer purchase frequency versus spending.
- Cohort retention.
- RFM segment distribution.
- Historical CLV distribution.
- Review scores by delivery performance.

Delivered product revenue was reconciled across the relevant SQL and Python outputs with **zero discrepancy**.

### 6. Power BI Reporting Layer

**SQL scripts:** `sql/11_build_powerbi_views.sql` and `sql/11_validate_powerbi_views.sql`

Created four PostgreSQL reporting views:

- `analytics.vw_fact_orders`
- `analytics.vw_fact_order_items`
- `analytics.vw_dim_customer`
- `analytics.vw_fact_cohort_retention`

Documented the Power BI data model, DAX measures, and dashboard construction process.

---

## Key Verified Findings

### Business Scale & Revenue

- **99,441** total orders.
- **96,478** delivered orders.
- **96,096** unique customers.
- **93,358** customers with at least one delivered purchase.
- **BRL 13,221,498.11** in delivered product revenue across **110,197** delivered order-item rows.

### Repeat Purchase Behaviour

- **90,557 customers (97%)** with delivered purchases placed exactly one order.
- **2,801 customers (3%)** placed two or more delivered orders.
- Repeat customers contributed approximately **5.60%** of total delivered product revenue.

This indicates a strong concentration of purchasing activity among one-time customers. However, the dataset's finite observation window means customers should not automatically be classified as permanently inactive.

### Historical Customer Lifetime Value

This project calculates **historical CLV**, not predictive CLV.

- The High Value segment contained **31,123 customers (32.39%)**.
- This segment generated **BRL 10,455,736.60** in historical CLV.
- Mean historical CLV: **BRL 335.95**.
- Median historical CLV: **BRL 231.27**.
- **2,738 customers** had no completed purchases and therefore had no scored historical CLV.

Customer value segments were created using relative, tie-aware distribution-based thresholds rather than fixed monetary cutoffs.

### Product Category Performance

Top categories by delivered product revenue:

| Category          |          Revenue | Revenue Share |
| ----------------- | ---------------: | ------------: |
| Health & Beauty   | BRL 1,233,131.72 |         9.33% |
| Watches & Gifts   | BRL 1,166,176.98 |         8.82% |
| Bed, Bath & Table | BRL 1,023,434.76 |         7.74% |

Bed, Bath & Table also had the highest order volume, with **9,272 orders**.

The Computers category had a high average item price of **BRL 1,098.92**, across 199 items, with total revenue of **BRL 218,684.14**. High average item price does not necessarily imply high overall category revenue.

Additionally, **1,537 delivered item rows**, representing **BRL 170,726.63**, had missing product category names and were classified as Unknown.

### Statistical Findings

**1. Delivery Delays vs. Review Scores**

| Metric              |  Late | On-Time |
| ------------------- | ----: | ------: |
| Orders              | 7,661 |  88,163 |
| Median review score |   2.0 |     5.0 |

- Mann–Whitney U test: BH-adjusted `p < 0.0001`.
- Cliff's delta: **-0.5538 (large effect)**.

Late deliveries were strongly associated with lower review scores.

The bootstrapped median-difference confidence interval was `[-3.00, -3.00]`. Because review scores are discrete and bounded between 1 and 5, this degenerate interval should be interpreted cautiously alongside the score distributions and effect size. It does not establish that the population median difference is exactly three points.

**2. Repeat vs. One-Time Customer AOV**

| Metric     | Repeat Customers | One-Time Customers |
| ---------- | ---------------: | -----------------: |
| Customers  |            2,801 |             90,557 |
| Mean AOV   |       BRL 145.85 |         BRL 160.73 |
| Median AOV |       BRL 109.97 |         BRL 105.38 |

- Median AOV difference: **+BRL 4.59**.
- Bootstrapped 95% CI: **[BRL 0.66, BRL 7.41]**.
- Mann–Whitney U test: BH-adjusted `p = 0.000104`.
- Cliff's delta: **+0.0430 (negligible effect)**.

Repeat customers had a slightly higher median AOV, but the effect size was negligible. One-time customers had a higher mean AOV, influenced by the right-skewed spending distribution.

These findings describe associations in the observed data, not causal relationships.

For the complete analysis and methodology, see [Business Insights & Recommendations](reports/business_insights_and_recommendations.md).

---

## Power BI Dashboard

The interactive Power BI report is available at:

`dashboard/Customer Behavior Project.pbix`

Supporting documentation:

- [Power BI Data Model](dashboard/POWER_BI_DATA_MODEL.md)
- [Power BI Build Guide](dashboard/POWER_BI_BUILD_GUIDE.md)
- [DAX Measures](dashboard/DAX_MEASURES.md)

### Dashboard Pages

The report contains three pages:

1. **Business Overview** — Overall business performance, monthly revenue and order trends, delivery performance, and review distribution.
2. **Customer Insights** — Customer purchase behavior, RFM segmentation, historical CLV, and cohort retention.
3. **Product Performance** — Category revenue, item sales, average item prices, and monthly product revenue trends.

### Dashboard Screenshots

Screenshots can be added to `dashboard/screenshots/` after exporting the three report pages from Power BI Desktop.

Suggested filenames:

- `01_business_overview.png`
- `02_customer_insights.png`
- `03_product_performance.png`

---

## Business Recommendations

Based on the analytical findings, the following actions are recommended:

1. **Prioritize on-time delivery performance** — Investigate late-delivery bottlenecks by seller and state to improve fulfillment quality and customer satisfaction.
2. **Improve first-to-second purchase conversion** — Develop post-purchase retention campaigns for one-time customers, using relevant cross-sell recommendations and follow-ups.
3. **Target potential retention opportunities** — Engage the 1,780 customers classified as Potential Loyalists and Customers Needing Attention through RFM segmentation.
4. **Protect high-performing product categories** — Monitor inventory and customer experience in top-revenue categories such as Health & Beauty and Watches & Gifts, while evaluating high-average-price categories separately.
5. **Run targeted win-back campaigns** — Test re-engagement strategies for the 69 customers classified as At Risk or Cannot Lose Them.
6. **Improve product category metadata** — Investigate missing category information to reduce the number of items classified as Unknown. A target below 0.2% is proposed as an operational improvement goal, not a result derived from the analysis.

---

## How to Reproduce

### Prerequisites

- Python 3.10 or later.
- PostgreSQL.
- Power BI Desktop (for dashboard exploration).
- The eight Olist CSV files downloaded from Kaggle.

### 1. Clone the Repository

```bash
git clone https://github.com/chhavisethi5/buyer-track
cd buyer-track
```

### 2. Create a Virtual Environment

```bash
python -m venv .venv
```

Activate it:

```bash
# Windows
.venv\Scripts\activate

# macOS / Linux
source .venv/bin/activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

### 3. Download and Place the Dataset

Download the [Olist Brazilian E-Commerce Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce).

Place the eight required CSV files in:

```text
data/raw/
```

The geolocation CSV is not required.

### 4. Configure PostgreSQL

Create a PostgreSQL database named `buyer_track`.

Create a `.env` file in the project root:

```env
PG_HOST=localhost
PG_PORT=5432
PG_DATABASE=buyer_track
PG_USER=your_postgres_username
PG_PASSWORD=your_postgres_password
```

Do not commit this file to Git.

Create the `raw`, `clean`, and `analytics` schemas in PostgreSQL.

### 5. Import the Raw CSV Files

Import the eight CSV files into the `raw` schema before running Notebook 02.

Use the following table names:

| CSV File                                | PostgreSQL Table                    |
| --------------------------------------- | ----------------------------------- |
| `olist_customers_dataset.csv`           | `customers`                         |
| `olist_orders_dataset.csv`              | `orders`                            |
| `olist_order_items_dataset.csv`         | `order_items`                       |
| `olist_order_payments_dataset.csv`      | `order_payments`                    |
| `olist_order_reviews_dataset.csv`       | `order_reviews`                     |
| `olist_products_dataset.csv`            | `products`                          |
| `olist_sellers_dataset.csv`             | `sellers`                           |
| `product_category_name_translation.csv` | `product_category_name_translation` |

Preserve ZIP codes and identifier columns as text. In particular, ZIP codes must not lose leading zeros during import.

The cleaning notebook expects the raw tables to exist and does not perform the initial CSV import.

### 6. Run the Notebooks

Run the notebooks in the following order:

1. `notebooks/01_data_understanding.ipynb`
2. `notebooks/02_data_cleaning.ipynb`

After the raw data has been imported and cleaned tables have been created, execute the SQL scripts in order.

### 7. Execute the SQL Scripts

Run each build script followed by its corresponding validation script:

| Build Script                    | Validation Script                  |
| ------------------------------- | ---------------------------------- |
| `01_build_order_level.sql`      | `02_validate_order_level.sql`      |
| `03_build_customer_level.sql`   | `04_validate_customer_level.sql`   |
| `05_build_cohort_retention.sql` | `06_validate_cohort_retention.sql` |
| `07_build_rfm_segmentation.sql` | `08_validate_rfm_segmentation.sql` |
| `09_build_customer_clv.sql`     | `10_validate_customer_clv.sql`     |
| `11_build_powerbi_views.sql`    | `11_validate_powerbi_views.sql`    |

Execute the scripts from the `sql/` directory against the `buyer_track` database.

### 8. Complete the Analysis

After the analytical SQL tables have been created, run:

3. `notebooks/03_statistical_analysis.ipynb`
4. `notebooks/04_customer_behavior_analysis.ipynb`

The visualizations will be saved in the `visualizations/` directory.

### 9. Open the Power BI Dashboard

Open:

`dashboard/Customer Behavior Project.pbix`

Connect the PostgreSQL data source to your local `buyer_track` database and refresh the reporting views if required.

Refer to the Power BI build guide and data model documentation for additional details.

##