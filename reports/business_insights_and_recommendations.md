# Business Insights & Recommendations Report — `buyer-track`

**Project:** Customer Behavior & Retention Analytics (Olist Brazilian E-Commerce Dataset)  
**Observation Window:** September 2016 – August 2018 (delivered orders); fixed `analysis_date = 2018-10-17`  
**Currency:** Brazilian Real (BRL)

---

## 1. Executive Summary

This report summarizes validated findings from the PostgreSQL `analytics` layer, statistical hypothesis tests (`notebooks/03_statistical_analysis.ipynb`), and exploratory analysis (`notebooks/04_customer_behavior_analysis.ipynb`) covering **99,441 total orders**, **96,478 delivered orders**, and **96,096 unique customers** (`customer_unique_id`).

Key takeaways:
- **Revenue scale:** Delivered orders generated **BRL 13,221,498.11** in product revenue across **110,197 delivered item rows** (reconciled identically across `analytics.order_level`, `analytics.customer_level`, `clean.order_items`, and Power BI reporting views).
- **Retention bottleneck:** **97.00%** of delivered-order customers (`90,557` of `93,358`) purchased only once; only **3.00%** (`2,801`) placed 2 or more delivered orders.
- **Delivery reliability & satisfaction:** Late delivered orders (`n = 7,661`) had a median review score of **2.0** vs. **5.0** for on-time orders (`n = 88,163`) — a **large** negative association (Cliff's delta = `-0.5538`, BH-adjusted `p < 0.0001`).
- **AOV difference between repeat and one-time buyers:** Statistically significant due to sample size (`p = 0.000104`), but **practically negligible** (Cliff's delta = `+0.0430`, median difference = `+4.59 BRL`).
- **Concentrated historical CLV:** The `High Value` tercile (`31,123` customers, `32.39%`) accounts for **BRL 10,455,736.60** in historical spend (`mean = BRL 335.95`, `median = BRL 231.27`).

---

## 2. Key Customer Behavior Findings

- **Total unique customers:** `96,096` (`93,358` with ≥ 1 delivered purchase; `2,738` with `0` completed purchases, `2.85%`).
- **Monthly volume & revenue:** Delivered orders peaked in **November 2017** (`7,289` delivered orders; **BRL 987,765.37** product revenue; **BRL 165,598.83** freight; AOV **BRL 158.23**) and remained strong from January–August 2018 (`6,099–7,069` delivered orders/month; AOV **BRL 147.39–167.25**).
- **Spend concentration by purchase frequency** (among `93,358` customers with ≥ 1 delivered purchase):

| Frequency Group | Customers | Share of Customers | Total Historical Spend (BRL) | Share of Spend |
|---|---:|---:|---:|---:|
| 1 order | 90,557 | 97.00% | 14,555,586.29 | 94.40% |
| 2 orders | 2,573 | 2.76% | 748,811.57 | 4.86% |
| 3 orders | 181 | 0.19% | 78,333.95 | 0.51% |
| 4–5 orders | 37 | 0.04% | 28,693.88 | 0.19% |
| 6+ orders | 10 | 0.01% | 8,348.06 | 0.05% |

Repeat buyers (`3.00%` of purchasing customers) contributed **5.60%** of total historical spend (product revenue + freight).

---

## 3. Repeat Purchase & Cohort Retention Findings

- **Cohort coverage:** `23` monthly cohorts (`2016-09` through `2018-08`), `219` observed `(cohort_month, activity_month)` rows, `cohort_index` `0–20`.
- **Acquisition vs. retention:** All cohorts start at `100.00%` retention in `cohort_index = 0` (`93,358` customers total). Unobserved future periods are left blank (`NULL`/`NaN`), not filled with zero.
- **Implication:** Monthly repeat purchase rates after month 0 are very low across the observed window, confirming that Olist behaves primarily as a single-transaction marketplace under this observation period.

---

## 4. RFM Segmentation Insights

Using tie-aware `CUME_DIST()` quintiles for **Recency** and **Monetary** and business-defined bands for **Frequency** (`1`, `2`, `3`, `4–5`, `6+` delivered orders):

| RFM Segment | Customers | Share | Total Historical Spend (BRL) |
|---|---:|---:|---:|
| Hibernating | 37,007 | 38.51% | 6,099,337.19 |
| Others | 36,288 | 37.76% | 5,740,458.85 |
| New Customers | 18,175 | 18.91% | 2,973,713.58 |
| No Completed Purchase | 2,738 | 2.85% | 0.00 *(unscored)* |
| Potential Loyalists | 1,181 | 1.23% | 362,352.07 |
| Customers Needing Attention | 599 | 0.62% | 181,225.94 |
| At Risk | 64 | 0.07% | 25,960.18 |
| Champions | 33 | 0.03% | 28,534.20 |
| Loyal Customers | 6 | 0.01% | 4,933.02 |
| Cannot Lose Them | 5 | 0.01% | 3,258.72 |

Because `97.00%` of purchasing customers placed only `1` delivered order, high-frequency segments (`Champions`, `Loyal Customers`, `Cannot Lose Them`) are naturally small. This reflects genuine buyer behavior rather than a scoring flaw.

---

## 5. Historical CLV Insights

> **Important:** `historical_clv` measures **observed past spend** (product revenue + freight on delivered orders). It is **not** predictive CLV and does not incorporate churn probability, discount rates, or acquisition costs.

| Value Segment | Customers | Mean Historical CLV (BRL) | Median Historical CLV (BRL) | Total Historical CLV (BRL) |
|---|---:|---:|---:|---:|
| High Value | 31,123 | 335.95 | 231.27 | 10,455,736.60 |
| Medium Value | 31,137 | 109.61 | 107.78 | 3,412,999.67 |
| Low Value | 31,098 | 49.88 | 50.09 | 1,551,037.48 |
| No Completed Purchase | 2,738 | NULL | NULL | 0.00 *(unscored)* |

- `High Value` exhibits a strong right skew (`mean = 335.95` vs. `median = 231.27`), driven by high-ticket and multi-order customers.
- Customers with `0` completed purchases remain unscored (`NULL`).

---

## 6. Product Category Performance Insights

Across `110,197` delivered item rows (mapped to English category names; `1,537` items totaling **BRL 170,726.63** mapped to `Unknown`):

**Top 5 Categories by Delivered Product Revenue:**

| Category | Orders | Product Revenue (BRL) | Revenue Share | Order Share | Avg Item Price (BRL) |
|---|---:|---:|---:|---:|---:|
| `health_beauty` | 8,647 | 1,233,131.72 | 9.33% | 8.96% | 130.28 |
| `watches_gifts` | 5,495 | 1,166,176.98 | 8.82% | 5.70% | 199.04 |
| `bed_bath_table` | 9,272 | 1,023,434.76 | 7.74% | 9.61% | 93.44 |
| `sports_leisure` | 7,530 | 954,852.55 | 7.22% | 7.80% | 113.25 |
| `computers_accessories` | 6,530 | 888,724.61 | 6.72% | 6.77% | 116.26 |

**Notable category contrasts:**
- `bed_bath_table` leads in **order volume** (`9,272` orders, `9.61%` share) but ranks 3rd in revenue due to a lower average item price (**BRL 93.44**).
- `watches_gifts` generates `8.82%` of revenue from only `5.70%` of orders (**BRL 199.04** avg item price).
- Among categories with ≥ 50 items, the highest average item prices are `computers` (**BRL 1,098.92**, `199` items), `small_appliances_home_oven_and_coffee` (**BRL 638.21**, `73` items), and `home_appliances_2` (**BRL 467.33**, `231` items).

---

## 7. Delivery Performance & Customer Satisfaction Findings

From `95,824` eligible delivered orders (`654` excluded: `8` missing delivery date, `646` missing review score):
- **Late orders (`n = 7,661`, `8.00%` of eligible):** Mean review score `2.567`, median `2.0`, IQR `1.0–4.0`.
- **On-time orders (`n = 88,163`, `92.00%` of eligible):** Mean review score `4.294`, median `5.0`, IQR `4.0–5.0`.

---

## 8. Statistical Analysis Findings (α = 0.05, Two-Sided, BH-Adjusted)

| Test | Sample Sizes (`n1` / `n2`) | Mann–Whitney U | Raw p-value | BH-Adjusted p-value | Cliff's Delta | Median Diff (95% Bootstrap CI) | Practical Significance |
|---|---:|---:|---:|---:|---:|---:|---|
| Delivery Delays vs. Review Score (`Late − On-Time`) | 7,661 / 88,163 | 150,680,825.5 | `< 0.0001` | `< 0.0001` | **`-0.5538`** | **`-3.00` (`[-3.00, -3.00]`)** | **Large** |
| Repeat vs. One-Time AOV (`Repeat − One-Time`) | 2,801 / 90,557 | 132,278,203.0 | `0.000104` | `0.000104` | **`+0.0430`** | **`+4.59` BRL (`[0.66, 7.41]`)** | **Negligible** |

- These findings demonstrate **statistical association**, not causation.
- **Methodological caution (bootstrap CI):** Because review scores are discrete integers (1–5) heavily concentrated at `1` and `5`, the bootstrapped 95% CI for the delivery-delay median difference is degenerate (`[-3.00, -3.00]`). This should **not** be interpreted as proof that the true population median difference is literally 3.00 points; interpret it alongside the full observed distributions and Cliff's delta (`-0.5538`, Large).
- In Analysis 2, one-time buyers actually show a higher *mean* AOV (`160.73` vs. `145.85` BRL) because of right-tail outliers; the median difference is tiny (`+4.59` BRL).

---

## 9. Business Recommendations

1. **Prioritize On-Time Delivery Performance**
   - *Supporting finding:* Late deliveries (`8.00%` of eligible delivered orders) are associated with a 3-point lower median review score (Cliff's delta = `-0.5538`, Large).
   - *Action:* Audit late-order bottlenecks by seller and state, enforce tighter estimated-delivery buffers where carriers underperform, and trigger proactive delay notifications.
   - *Target outcome:* Higher customer satisfaction and lower 1-star review volume.
   - *Measurement:* Monthly late-delivery rate (%), share of 1-star reviews on delivered orders, and average review score.

2. **Launch Structured Post-Purchase Retention for `New Customers`**
   - *Supporting finding:* `97.00%` of purchasing customers bought only once; `New Customers` (`18,175` customers, `BRL 2.97M` spend) are the freshest convertible pool.
   - *Action:* Run automated 30- and 60-day post-delivery follow-ups with category-relevant cross-sell recommendations and first-repeat incentives.
   - *Target outcome:* Increase 2nd-order conversion and improve month-1 to month-3 cohort retention.
   - *Measurement:* Repeat purchase rate (`%` of customers with ≥ 2 delivered orders) and 90-day cohort retention.

3. **Re-Engage `Potential Loyalists` and `Customers Needing Attention`**
   - *Supporting finding:* These two repeat-buyer segments total `1,780` customers (`BRL 543,578.01` historical spend) who already demonstrated repeat intent.
   - *Action:* Target them with personalized replenishment reminders and loyalty perks before they slide into `Hibernating` or `At Risk`.
   - *Target outcome:* Preserve existing repeat-buyer momentum and lift 12-month spend per repeat customer.
   - *Measurement:* Segment migration rate (e.g., % moving to `Champions` / `Loyal Customers`) and incremental delivered orders.

4. **Protect Top-Revenue Categories and Monitor High-Price Categories (`health_beauty`, `watches_gifts`, `computers`)**
   - *Supporting finding:* `health_beauty` (`9.33%`) and `watches_gifts` (`8.82%`) are the top overall revenue-generating categories. By contrast, `computers` has a very high average item price (`BRL 1,098.92`), but represents a much smaller overall revenue base (`BRL 218,684.14` across `199` items) — high average item price alone does not imply high total revenue importance.
   - *Action:* Prioritize inventory availability and seller SLA compliance on top revenue-generating categories, while maintaining careful delivery/packaging quality on high-ticket categories where a single delayed or damaged item carries high per-order value.
   - *Target outcome:* Protect core revenue drivers and reduce high-ticket customer dissatisfaction.
   - *Measurement:* Category revenue share, category-level late-delivery rate, and category average review score.

5. **Run Win-Back Pilots on `At Risk` and `Cannot Lose Them` Repeat Buyers**
   - *Supporting finding:* `69` long-inactive repeat buyers (`64 At Risk`, `5 Cannot Lose Them`) have already spent `BRL 29,218.90` historically.
   - *Action:* Test low-cost, targeted win-back outreach (survey + tailored offer) on this small group rather than blanket discounting all `37,007 Hibernating` one-time buyers.
   - *Target outcome:* Cost-efficient reactivation of proven repeat buyers.
   - *Measurement:* Reactivation rate within 60 days and net incremental margin per reactivated customer.

6. **Remediate Missing Product Category Metadata (`Unknown`)**
   - *Supporting finding:* `1,537` delivered item rows (`BRL 170,726.63` product revenue) have missing category names mapped to `Unknown`.
   - *Action:* Enforce mandatory category tagging at seller listing time and backfill missing mappings where possible.
   - *Target outcome:* More accurate merchandising, cross-sell targeting, and category reporting.
   - *Measurement:* Share of delivered items and revenue classified as `Unknown` (proposed operational target: `< 0.2%`; not derived from the analysis).

---

## 10. Limitations of the Analysis

- **Observational data (no causation):** Associations between delivery delays and review scores, or between repeat status and AOV, may reflect unmeasured confounders (product type, seller quality, region, price).
- **Fixed observation window:** Data spans 2016–2018; later cohorts naturally have fewer observable months, and historical CLV is right-censored.
- **No margin, cost, or marketing data:** Revenue and CLV reflect gross product + freight values, not net profit, acquisition cost (CAC), or discount spend.
- **Single-order skew:** `97.00%` of purchasing customers bought once, limiting statistical power and nuance for high-frequency segments.
- **Non-homogeneous segments/categories:** Aggregate metrics mask differences across states, sellers, and product categories.

---

## 11. Suggested Future Analysis

1. **Predictive CLV & churn modeling** (e.g., BG/NBD + Gamma-Gamma) to complement historical CLV once longer observation windows are available.
2. **Geographic & seller-level delivery analysis** using `clean.sellers` and customer state/city to pinpoint specific logistics bottlenecks.
3. **Review text & sentiment analysis** on non-NULL Portuguese review comments (`review_comment_message`) to uncover root causes of 1-star ratings beyond delivery delays.
4. **Controlled A/B retention experiments** measuring incremental lift of post-purchase incentives for `New Customers`.
