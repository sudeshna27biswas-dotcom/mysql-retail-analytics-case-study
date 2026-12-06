# 🛒 Retail Sales & Customer Loyalty Analytics (MySQL)

An end-to-end **SQL Data Cleaning, Exploratory Data Analysis (EDA), and Customer Segmentation** case study built in **MySQL 8.0+**. This project transforms raw, messy retail transaction logs into actionable inventory restock alerts, revenue trend tracking, and an **RFM (Recency, Frequency, Monetary)** customer loyalty model.

---

## 📌 Business Objectives
1. **Data Hygiene & Standardization:** Audit and clean raw CSV tables before running financial aggregations.
2. **Product & Inventory Optimization:** Identify top-performing SKUs, dead stock, and immediate restock risks (`TotalUnitsSold > StockLevel`).
3. **Customer Segmentation & Loyalty:** Categorize customers by purchase volume, calculate repeat-purchase intervals, and isolate the top 5% VIP spenders.
4. **Time-Series Revenue Tracking:** Track daily cumulative revenue and Month-over-Month (MoM) growth momentum.

---

## 🗂️ Database Schema (`retail_analysis`)
The analysis integrates three relational tables:
* **`c_profile`** (`CustomerID`, `Age`, `Gender`, `Location`, `JoinDate`) — 1,000 registered customer records.
* **`p_inventory`** (`ProductID`, `ProductName`, `Category`, `StockLevel`, `Price`) — 200 catalog items across multiple retail categories.
* **`s_transaction`** (`TransactionID`, `CustomerID`, `ProductID`, `QuantityPurchased`, `TransactionDate`, `Price`) — 5,000+ retail order records.

---

## 🧹 Data Cleaning & Quality Audit
Before calculating KPIs, an initial data audit uncovered **four critical data anomalies** that would have skewed revenue and demographic metrics by over \$350,000:

| Anomaly Discovered | Affected Table & Records | Resolution Applied in SQL |
| :--- | :--- | :--- |
| **Duplicate Transactions** | `s_transaction` (`TransactionID` 4999 & 5000 appeared twice) | Deduplicated using `ROW_NUMBER() OVER (PARTITION BY TransactionID ...)` |
| **Pricing Mismatch (100x Error)** | `s_transaction` (`ProductID = 51` recorded as `9312` instead of `93.12`) | Synchronized against master catalog prices via a multi-table `UPDATE ... JOIN` |
| **Hidden Whitespace & Outliers** | `c_profile` (blank/carriage-return `Location` fields; `CustomerID = 668` had `Age = 131`) | Replaced non-alphabetic locations with `'Unknown'` (`NOT REGEXP '[A-Za-z]'`) and set unrealistic ages (`> 100`) to `NULL` |
| **Non-Standard Text Dates** | `JoinDate` & `TransactionDate` stored as `DD-MM-YYYY` strings | Converted in-place to native MySQL `DATE` types using `STR_TO_DATE()` with idempotent `LIKE` guards |

---

## 🧠 Key SQL Techniques Demonstrated
* **Data Manipulation & DDL:** Multi-table `UPDATE` with `JOIN`, `ALTER TABLE ... MODIFY COLUMN`, `STR_TO_DATE()`, and `REGEXP` pattern matching.
* **Joins & Conditional Logic:** `LEFT JOIN` anti-patterns for zero-sale detection, `COALESCE()`, `CASE WHEN` bucketing, and `HAVING` filtering.
* **Common Table Expressions (CTEs):** Modular, multi-step query pipelines (`WITH` clauses) for readable business logic.
* **Window Functions:**
  * `ROW_NUMBER()` for record deduplication.
  * `DENSE_RANK() OVER (PARTITION BY Category ...)` for top-3 category leaderboards.
  * `LAG()` + `DATEDIFF()` for repeat-order cadence and Month-over-Month (MoM) percentage growth.
  * `SUM() OVER (ORDER BY TransactionDate)` for daily cumulative revenue.
  * `NTILE(20)` and `NTILE(4)` for Top 5% Customer Lifetime Value (CLV) and RFM loyalty scoring.

---

## 📊 Key Analytical Findings & Business Recommendations

### 🔍 Key Findings from SQL Analysis
* **Revenue Distortion Prevented:** Correcting the 100x pricing anomaly on `ProductID = 51` (`9312` → `93.12`) eliminated over **$350,000** in inflated revenue reporting, revealing **`Product_17` (Beauty & Health)** as the true #1 revenue-generating SKU (**$9,450.00** across **100 units sold**), followed by `Product_87` ($7,817.24) and `Product_179` ($7,388.26).
* **Inventory & Stockout Risks:** Identified **18 products** requiring immediate action—led by high-velocity SKUs in `Restock Immediately` status where cumulative demand exceeded current warehouse stock (including **`Product_93` with `0` units left** after 79 sales, `Product_119` with 17 units left, and `Product_187` with 35 units left).
* **Customer Purchase Distribution & High Retention:** Segmented all 1,000 registered users into four behavioral tiers—revealing **55.9% `Mid` (559 buyers, 11–30 units)**, **42.3% `Low` (423 buyers, 1–10 units)**, **1.1% `No Orders` (11 unactivated users)**, and **0.7% `High Value` (7 VIP buyers, >30 units)**.
* **Repeat Purchase Cadence:** **95.0% of all registered users (950 out of 1,000)** are repeat buyers (`TotalOrders > 1`), with top-frequency customers (`CustomerID` 664, 39, and 670 placing 12–14 orders) reordering every **11.7 to 16.3 days** on average.
* **Monthly Revenue & MoM Trends:** Peak monthly revenue occurred in **January 2023 ($104,289.18)** and **March 2023 ($103,271.49, +6.81% MoM rebound)**, before tapering in **July 2023 ($90,981.75, -10.99% MoM)** due to partial/late-month order volume.

### 💡 Actionable Business Recommendations
1. **Automate Warehouse Reorder Triggers:** Immediately restock the **18 flagged SKUs**—prioritizing zero-stock `Product_93` and fast-moving Beauty & Health items (`Product_187`, `Product_90`)—by setting automated reorder alerts when `StockLevel` drops below 30-day rolling demand.
2. **Convert `Low` Tier Buyers into `Mid` Tier Regulars:** Since **42.3% (423 customers)** sit in the `Low` segment (1–10 units) and top repeat buyers order roughly every **2 weeks**, launch targeted 15-day post-purchase cross-sell campaigns to lift order frequency.
3. **Protect VIP & RFM Champions:** Enroll the **7 `High Value` (>30 units) buyers** and `444` RFM `Champions` into an early-access loyalty program, while sending win-back incentives to the **11 `No Orders` sign-ups** and `At Risk` (`R_Score = 1`) customers.

---

## 📂 Repository Structure
```text
├── data/
│   ├── customer_profiles.csv       # Raw customer demographic dataset
│   ├── product_inventory.csv       # Master product catalog & stock levels
│   └── sales_transaction.csv       # Raw point-of-sale transaction logs
├── retail_analytics_case_study.sql # Complete, idempotent MySQL pipeline (13 queries)
└── README.md                       # Project documentation & data audit summary
```

---

## 🚀 How to Run This Project
1. Create a schema named `retail_analysis` in **MySQL Workbench** (8.0+).
2. Import the three CSV files from `/data` into tables named `c_profile`, `p_inventory`, and `s_transaction` using the **Table Data Import Wizard**.
3. Open `retail_analytics_case_study.sql` and execute the script from top to bottom.

