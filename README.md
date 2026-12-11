# Olist E-Commerce BI & Data Engineering (2016–2018)

An end-to-end Business Intelligence and SQL analytics project examining marketplace growth, order fulfillment SLAs, merchant and geographic concentration, individual seller performance, customer retention, payment mix, and low-review drivers across the [Brazilian E-Commerce Public Dataset by Olist on Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (2016–2018).

> **Interactive Report:** [Download the Power BI Report (.pbix)]([https://github.com/SergioArboleda21/olist-marketplace-powerbi/releases/download/v1.0/your-file-name.pbix](https://github.com/SergioArboleda21/olist-marketplace-powerbi/releases/download/v1.0/project.pbix))

---

## Data Source

* **Dataset:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) — public e-commerce dataset containing ~100,000 orders made at multiple marketplaces in Brazil from 2016 to 2018, covering order status, timestamps, pricing, freight, payment methods, customer/seller locations, product categories, and customer reviews.

---

## Executive Snapshot

* **Realized GMV:** **$13.49M** across **96K** delivered orders, with **Total Freight** representing **14.2%** of merchandise value and total payment value reaching **$16.01M**.
* **Fulfillment & SLA Performance:** **93.2%** on-time delivery overall (**93.23%** / **89.94K** on-time vs. **6.77%** / **6.53K** late), driven by **9.33** average carrier transit days (vs. **0.43** approval days and **3.29** seller dispatch days) and a **2.02-point** review score drop on late deliveries (**2.27** vs. **4.29**).
* **Marketplace & Customer Dynamics:** **4.09 / 5.0** average review score, **64.4%** of GMV (**$6.7M**) concentrated in **São Paulo (`SP`)** across **3,095** active sellers, and a **3.1%** repeat customer rate (**96.99%** one-time buyers; **1.03** orders per unique customer).

---

## Architecture & Tech Stack

* **SQL Data Engineering (`Project.sql` / T-SQL):** Staged raw marketplace tables, engineered cleaned star-schema dimension and fact views (`vw_dim_customer`, `vw_dim_orders`, `vw_dim_product`, `vw_dim_seller`, `vw_fact_order_items`, `vw_fact_order_payments`, plus `Dim_Date` and `Time Intelligence`), and ran data quality checks prior to BI reporting.
* **Semantic Model & DAX:** Centralized KPIs and diagnostic metrics inside a dedicated `_Measures` table (including `Realized GMV`, `Delivered Orders`, `On-Time Delivery %`, `Avg Review Score`, `Late-Delivery Review Spread`, `Corridor On-Time %`, `Seller Avg Dispatch Days`, `SP GMV Share %`, and `Repeat Customer Rate %`).
* **Power BI Reporting:** Designed a 5-page report with cross-filtering, bookmarks, and a `seller_id` drillthrough audit view.

---

## Core Business Questions & Data-Backed Answers

### 1. Executive Overview — Marketplace Growth & Overall Health
* **Question:** How has Olist grown in revenue and order volume over time, how reliably do purchased orders convert into completed deliveries, and what is the baseline level of delivery punctuality, satisfaction, and repeat buying?
* **Answer:** Between 2016 and 2018, Olist generated **$13.49M in Realized GMV** across **96K Delivered Orders**, peaking in November 2017 (~$1.0M / ~7.5K orders) before stabilizing around $0.85M–$1.0M per month in 2018. Almost all purchased orders convert to `delivered` status (~3% combined drop-off across `shipped`, `canceled`, and `unavailable`), achieving **93.2% On-Time Delivery** and a **4.09 / 5.0 Avg Review Score**, while growth relies heavily on new buyer acquisition given a **3.1% Repeat Customer Rate**.

![Executive Overview](Screenshot%202026-12-10%20193606.png)

### 2. Operations & SLA Diagnostics — Fulfillment Bottlenecks & Late-Delivery Impact
* **Question:** Where do delays occur across the fulfillment stages, how much do late deliveries hurt review scores, and which state-to-state shipping corridors fail most often?
* **Answer:** **Carrier transit (9.33 days)** accounts for roughly 71% of total fulfillment time compared to **0.43 days** for payment approval and **3.29 days** for seller dispatch. While **93.23% (89.94K)** of delivered orders arrive on time with a **4.29** average review score, the **6.77% (6.53K)** that arrive late drop to **2.27**—a **2.02-point satisfaction penalty**—with acute SLA failures concentrated on specific interstate corridors such as `MA -> AL` (`25.0%` on-time) and `MS -> BA` (`33.3%`).

![Operations & SLA Diagnostics](Screenshot%202026-12-10%20193621.png)

### 3. Categories & Seller Concentration — Revenue Drivers & Supply Risk
* **Question:** Which product categories and merchant states generate the most GMV, how heavily does the marketplace depend on top regions like São Paulo, and which high-revenue sellers show warning signs in ratings or on-time delivery?
* **Answer:** Revenue is led by **`health_beauty` (~$1.25M)**, **`watches_gifts` (~$1.20M)**, **`bed_bath_table` (~$1.04M)**, **`sports_leisure` (~$0.98M)**, and **`computers_accessories` (~$0.91M)**, with freight representing **14.2%** of GMV. Supply is heavily concentrated in **São Paulo (`SP`)**, which generates **$6.7M (64.4% of total GMV)** across **3,095 active sellers**, while merchant comparisons reveal quality divergence among top-revenue accounts—for example, top-3 seller `7c67e144...` ($186.3K GMV) averages only **3.49** stars compared to peers above **4.20**.

![Categories & Seller Concentration](Screenshot%202026-12-10%20193632.png)

### 4. Seller Audit — Individual Merchant Root-Cause Investigation
* **Question:** For a specific merchant of interest, what is their exact sales volume, dispatch speed, on-time rate, star-rating breakdown, and order-by-order history?
* **Answer:** Drilling into an underperforming top merchant (`7c67e144...` in Itaquaquecetuba, SP) shows **$186.31K in Realized GMV** across **967 Delivered Orders** and a **3.49 Avg Review Score**. Although **Corridor On-Time %** sits at **90.8%** due to conservative carrier delivery windows, **Seller Avg Dispatch Days** averages **12.18 days** (nearly 4x slower than the 3.29-day marketplace average), resulting in a polarized rating profile where ~25% of orders receive 1–2 stars (~190 one-star and ~55 two-star reviews).

![Seller Audit](Screenshot%202026-12-10%20193642.png)

### 5. Customer Retention & Payments — Loyalty, Payment Mix & Low-Review Drivers
* **Question:** How many customers come back to buy again, which payment methods drive spending, and what categories and delivery outcomes explain low (1–2 star) reviews?
* **Answer:** Out of **96,096 unique buyers**, **96.99% (93.21K)** are one-time buyers and **3.01% (2.89K)** are repeat buyers (**3.1% Repeat Customer Rate**, **1.03 orders per unique customer**). Across **$16.01M in total payments**, **`credit_card` ($12.5M)** and **`boleto` ($2.9M)** account for over 96% of volume, while **14,598 low-review item orders** cluster in **`bed_bath_table` (1,653)**, **`health_beauty` (1,175)**, and **`furniture_decor` (1,115)**—with **66.7% (1,103)** of `bed_bath_table`'s low ratings occurring on **On-Time** deliveries rather than late shipments.

![Customer Retention & Payments](Screenshot%202026-12-10%20193650.png)

---

## Repository Structure

```text
olist-marketplace-powerbi/
├── README.md
├── Project.sql
└── images/
