# mysql-retail-analytics-case-study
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

