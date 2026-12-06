/* ============================================================================
   RETAIL ANALYTICS CASE STUDY — END-TO-END SQL PIPELINE
   Database: MySQL 8.0+
   Tables:   c_profile (Customers), p_inventory (Products), s_transaction (Sales)
   ============================================================================ */

USE retail_analysis;

-- Disable safe updates to allow bulk data-cleaning transformations
SET SQL_SAFE_UPDATES = 0;

/* ============================================================================
   PART 1: DATA CLEANING & HYGIENE
   ============================================================================ */

-- 1. Identify & Remove Duplicate Transactions (TransactionID 4999 & 5000)
SELECT 
    TransactionID, 
    COUNT(*) AS DuplicateCount
FROM s_transaction
GROUP BY TransactionID
HAVING COUNT(*) > 1;

CREATE TABLE s_transaction_clean AS
SELECT 
    TransactionID, 
    CustomerID, 
    ProductID, 
    QuantityPurchased, 
    TransactionDate, 
    Price
FROM (
    SELECT 
        *,
        ROW_NUMBER() OVER (PARTITION BY TransactionID ORDER BY TransactionDate) AS rn
    FROM s_transaction
) sub
WHERE rn = 1;

DROP TABLE s_transaction;
ALTER TABLE s_transaction_clean RENAME TO s_transaction;

-- 2. Fix Pricing Discrepancies (Sync ProductID = 51 from 9312 to 93.12)
UPDATE s_transaction st
JOIN p_inventory pi 
    ON st.ProductID = pi.ProductID
SET st.Price = pi.Price
WHERE st.ProductID = 51
  AND st.Price <> pi.Price;

-- 3. Handle Missing Locations & Unrealistic Age Outliers (CustomerID = 668, Age = 131)
UPDATE c_profile 
SET Location = 'Unknown'
WHERE Location IS NULL 
   OR Location NOT REGEXP '[A-Za-z]';

UPDATE c_profile
SET Age = NULL
WHERE Age > 100;

-- 4. Standardize String Dates (DD-MM-YYYY) to Proper MySQL DATE Types

UPDATE c_profile 
SET JoinDate = STR_TO_DATE(JoinDate, '%d-%m-%Y')
WHERE JoinDate LIKE '__-__-____';
ALTER TABLE c_profile MODIFY COLUMN JoinDate DATE;

UPDATE s_transaction 
SET TransactionDate = STR_TO_DATE(TransactionDate, '%d-%m-%Y')
WHERE TransactionDate LIKE '__-__-____';
ALTER TABLE s_transaction MODIFY COLUMN TransactionDate DATE;


/* ============================================================================
   PART 2: CORE CASE STUDY METRICS (PRODUCT, INVENTORY & LOYALTY)
   ============================================================================ */

-- 5. Product Revenue & Volume Ranking (High vs. Low Performing Products)
SELECT 
    pi.ProductID,
    pi.ProductName,
    pi.Category,
    COALESCE(SUM(st.QuantityPurchased), 0) AS TotalUnitsSold,
    ROUND(COALESCE(SUM(st.QuantityPurchased * st.Price), 0), 2) AS TotalRevenue
FROM p_inventory pi
LEFT JOIN s_transaction st 
    ON pi.ProductID = st.ProductID
GROUP BY pi.ProductID, pi.ProductName, pi.Category
ORDER BY TotalRevenue DESC;

-- 6. Dead Stock & Inventory Restock Risk Analysis
SELECT 
    pi.ProductID,
    pi.ProductName,
    pi.Category,
    pi.StockLevel AS CurrentStock,
    COALESCE(SUM(st.QuantityPurchased), 0) AS TotalUnitsSold,
    CASE 
        WHEN COALESCE(SUM(st.QuantityPurchased), 0) = 0 THEN 'Dead Stock'
        WHEN COALESCE(SUM(st.QuantityPurchased), 0) > pi.StockLevel THEN 'Restock Immediately'
        ELSE 'Sufficient'
    END AS InventoryStatus
FROM p_inventory pi
LEFT JOIN s_transaction st 
    ON pi.ProductID = st.ProductID
GROUP BY pi.ProductID, pi.ProductName, pi.Category, pi.StockLevel
HAVING InventoryStatus <> 'Sufficient'
ORDER BY TotalUnitsSold DESC;

-- 7. Customer Value Segmentation (No Orders, Low, Mid, High Value)
WITH CustomerPurchases AS (
    SELECT 
        cp.CustomerID,
        COALESCE(SUM(st.QuantityPurchased), 0) AS TotalQty
    FROM c_profile cp
    LEFT JOIN s_transaction st 
        ON cp.CustomerID = st.CustomerID
    GROUP BY cp.CustomerID
)
SELECT 
    CASE 
        WHEN TotalQty = 0 THEN 'No Orders'
        WHEN TotalQty BETWEEN 1 AND 10 THEN 'Low'
        WHEN TotalQty BETWEEN 11 AND 30 THEN 'Mid'
        ELSE 'High Value'
    END AS CustomerSegment,
    COUNT(*) AS CustomerCount
FROM CustomerPurchases
GROUP BY CustomerSegment
ORDER BY CustomerCount DESC;

-- 8. Repeat Purchase Frequency & Inter-Purchase Gap (Loyalty Analysis)
WITH OrderGaps AS (
    SELECT 
        CustomerID,
        TransactionID,
        TransactionDate,
        DATEDIFF(
            TransactionDate, 
            LAG(TransactionDate) OVER (PARTITION BY CustomerID ORDER BY TransactionDate, TransactionID)
        ) AS DaysBetweenOrders
    FROM s_transaction
)
SELECT 
    CustomerID,
    COUNT(TransactionID) AS TotalOrders,
    ROUND(AVG(DaysBetweenOrders), 1) AS AvgDaysBetweenOrders
FROM OrderGaps
GROUP BY CustomerID
HAVING COUNT(TransactionID) > 1
ORDER BY TotalOrders DESC, AvgDaysBetweenOrders ASC;

/* ============================================================================
   PART 3: ADVANCED ANALYTICS (CTEs, TIME-SERIES & WINDOW FUNCTIONS)
   ============================================================================ */

-- 9. Top 3 Revenue-Generating Products per Category
WITH ProductRevenue AS (
    SELECT 
        pi.ProductID,
        pi.ProductName,
        pi.Category,
        ROUND(COALESCE(SUM(st.QuantityPurchased * st.Price), 0), 2) AS TotalRevenue
    FROM p_inventory pi
    LEFT JOIN s_transaction st 
        ON pi.ProductID = st.ProductID
    GROUP BY pi.ProductID, pi.ProductName, pi.Category
),
RankedProducts AS (
    SELECT 
        *,
        DENSE_RANK() OVER (PARTITION BY Category ORDER BY TotalRevenue DESC) AS CategoryRank
    FROM ProductRevenue
)
SELECT * 
FROM RankedProducts
WHERE CategoryRank <= 3;

-- 10. Month-over-Month (MoM) Revenue Growth Percentage
WITH MonthlySales AS (
    SELECT 
        DATE_FORMAT(TransactionDate, '%Y-%m') AS SalesMonth,
        ROUND(SUM(QuantityPurchased * Price), 2) AS MonthlyRevenue
    FROM s_transaction
    GROUP BY SalesMonth
)
SELECT 
    SalesMonth,
    MonthlyRevenue,
    LAG(MonthlyRevenue) OVER (ORDER BY SalesMonth) AS PreviousMonthRevenue,
    ROUND(
        ((MonthlyRevenue - LAG(MonthlyRevenue) OVER (ORDER BY SalesMonth)) 
        / LAG(MonthlyRevenue) OVER (ORDER BY SalesMonth)) * 100, 
    2) AS MoM_Growth_Pct
FROM MonthlySales
ORDER BY SalesMonth;

-- 11. Daily Revenue & Cumulative Running Total
WITH DailySales AS (
    SELECT 
        TransactionDate,
        ROUND(SUM(QuantityPurchased * Price), 2) AS DailyRevenue
    FROM s_transaction
    GROUP BY TransactionDate
)
SELECT 
    TransactionDate,
    DailyRevenue,
    ROUND(SUM(DailyRevenue) OVER (ORDER BY TransactionDate), 2) AS CumulativeRevenue
FROM DailySales
ORDER BY TransactionDate;

-- 12. Customer Lifetime Value (CLV) — Top 5% VIP Customers
WITH CustomerSpend AS (
    SELECT 
        cp.CustomerID,
        cp.Age,
        cp.Gender,
        cp.Location,
        COUNT(st.TransactionID) AS TotalOrders,
        ROUND(SUM(st.QuantityPurchased * st.Price), 2) AS TotalSpend
    FROM c_profile cp
    INNER JOIN s_transaction st 
        ON cp.CustomerID = st.CustomerID
    GROUP BY cp.CustomerID, cp.Age, cp.Gender, cp.Location
),
RankedCustomers AS (
    SELECT 
        *,
        NTILE(20) OVER (ORDER BY TotalSpend DESC) AS SpendBucket
    FROM CustomerSpend
)
SELECT 
    CustomerID,
    Age,
    Gender,
    Location,
    TotalOrders,
    TotalSpend
FROM RankedCustomers
WHERE SpendBucket = 1
ORDER BY TotalSpend DESC;

-- 13. RFM (Recency, Frequency, Monetary) Customer Loyalty Scoring
WITH RFM_Base AS (
    SELECT 
        CustomerID,
        DATEDIFF((SELECT MAX(TransactionDate) FROM s_transaction), MAX(TransactionDate)) AS RecencyDays,
        COUNT(TransactionID) AS Frequency,
        ROUND(SUM(QuantityPurchased * Price), 2) AS Monetary
    FROM s_transaction
    GROUP BY CustomerID
),
RFM_Scores AS (
    SELECT 
        *,
        NTILE(4) OVER (ORDER BY RecencyDays DESC) AS R_Score,
        NTILE(4) OVER (ORDER BY Frequency ASC) AS F_Score,
        NTILE(4) OVER (ORDER BY Monetary ASC) AS M_Score
    FROM RFM_Base
)
SELECT 
    CustomerID,
    RecencyDays,
    Frequency,
    Monetary,
    CONCAT(R_Score, F_Score, M_Score) AS RFM_Code,
    CASE 
        WHEN R_Score = 4 AND F_Score = 4 AND M_Score = 4 THEN 'Champions'
        WHEN R_Score >= 3 AND F_Score >= 3 THEN 'Loyal Customers'
        WHEN R_Score = 1 THEN 'At Risk / Churned'
        ELSE 'Regular'
    END AS CustomerTier
FROM RFM_Scores
ORDER BY RFM_Code DESC, Monetary DESC;

-- Re-enable safe updates
SET SQL_SAFE_UPDATES = 1;
