Create database Retail;

Use Retail;

Select * 
from [dbo].[clean_sales]

Select * 
from clean_sales;

SELECT COUNT(*) AS total_rows
from clean_sales;

SELECT
    CAST( SUM(CASE WHEN Quantity > 0 THEN Revenue ELSE 0 END) AS DECIMAL(18,2)) AS gross_sales,
    CAST(-SUM(CASE WHEN Quantity < 0 THEN Revenue ELSE 0 END) AS DECIMAL(18,2)) AS return_value,
    CAST( SUM(Revenue)                                        AS DECIMAL(18,2)) AS net_sales
FROM clean_sales;

-- Q2: Monthly gross, returns, net, return rate, AOV, growth
WITH monthly AS (
    SELECT
        DATEFROMPARTS(YEAR(InvoiceDate),MONTH(InvoiceDate),1)      AS sales_month,
        SUM(CASE WHEN Quantity > 0 THEN Revenue ELSE 0 END)          AS gross_sales,
       -SUM(CASE WHEN Quantity < 0 THEN Revenue ELSE 0 END)          AS return_value,
        SUM(Revenue)                                                 AS net_sales,
        COUNT(DISTINCT CASE WHEN Quantity > 0 THEN InvoiceNo END)    AS orders
    FROM clean_sales
    GROUP BY DATEFROMPARTS(YEAR(InvoiceDate),MONTH(InvoiceDate),1)
)
SELECT
    sales_month,
    CAST(gross_sales  AS DECIMAL(18,2))                              AS gross_sales,
    CAST(return_value AS DECIMAL(18,2))                              AS return_value,
    CAST(net_sales    AS DECIMAL(18,2))                              AS net_sales,
    orders,
    CAST(return_value * 100.0 / gross_sales AS DECIMAL(5,2))         AS return_rate_pct,
    CAST(gross_sales / orders AS DECIMAL(18,2))                      AS aov,
    CAST((net_sales - LAG(net_sales) OVER (ORDER BY sales_month)) * 100.0
         / LAG(net_sales) OVER (ORDER BY sales_month) AS DECIMAL(8,2)) AS mom_growth_pct,
    CAST(gross_sales - return_value - net_sales AS DECIMAL(18,2))    AS check_diff
FROM monthly
ORDER BY sales_month;

-- Q3: Net sales by country with share of total
SELECT
    Country,
    COUNT(DISTINCT CASE WHEN Quantity > 0 THEN InvoiceNo END)        AS orders,
    CAST(SUM(CASE WHEN Quantity > 0 THEN Revenue ELSE 0 END) AS DECIMAL(18,2)) AS gross_sales,
    CAST(-SUM(CASE WHEN Quantity < 0 THEN Revenue ELSE 0 END) AS DECIMAL(18,2)) AS return_value,
    CAST(SUM(Revenue) AS DECIMAL(18,2))                              AS net_sales,
    CAST(SUM(Revenue) * 100.0 / SUM(SUM(Revenue)) OVER () AS DECIMAL(5,2)) AS pct_of_total
FROM clean_sales
GROUP BY Country
ORDER BY net_sales DESC;

-- Q4: Top 10 products by net sales
WITH product_sales AS (
    SELECT
        StockCode,
        MAX(Description)                                             AS Description,
        SUM(CASE WHEN Quantity > 0 THEN Quantity ELSE 0 END)         AS units_sold,
        SUM(Revenue)                                                 AS net_sales
    FROM clean_sales
    WHERE IsProduct = 1
    GROUP BY StockCode
),
ranked AS (
    SELECT *, RANK() OVER (ORDER BY net_sales DESC) AS sales_rank
    FROM product_sales
)
SELECT sales_rank, StockCode, Description, units_sold,
       CAST(net_sales AS DECIMAL(18,2)) AS net_sales
FROM ranked
WHERE sales_rank <= 10
ORDER BY sales_rank;

-- Q5: Repeat purchase rate (known customers only)
WITH customer_orders AS (
    SELECT CustomerID, COUNT(DISTINCT InvoiceNo) AS orders
    FROM clean_sales
    WHERE CustomerID IS NOT NULL
      AND Quantity > 0
    GROUP BY CustomerID
)
SELECT
    COUNT(*)                                                         AS total_customers,
    SUM(CASE WHEN orders > 1 THEN 1 ELSE 0 END)                      AS repeat_customers,
    SUM(CASE WHEN orders = 1 THEN 1 ELSE 0 END)                      AS one_time_customers,
    CAST(SUM(CASE WHEN orders > 1 THEN 1 ELSE 0 END) * 100.0
         / COUNT(*) AS DECIMAL(5,2))                                 AS repeat_rate_pct
FROM customer_orders;

-- Q6: View of cancelled invoices
GO
CREATE VIEW vw_cancelled_invoices AS
SELECT
    InvoiceNo,
    MIN(InvoiceDate)          AS cancel_date,
    Country,
    CustomerID,
    COUNT(*)                  AS lines_cancelled,
    SUM(-Quantity)            AS units_returned,
    -SUM(Revenue)             AS return_value
FROM clean_sales
WHERE LineType = 'Return'
GROUP BY InvoiceNo, Country, CustomerID;
GO

-- Use it like a table
SELECT TOP 10 * FROM vw_cancelled_invoices
ORDER BY return_value DESC;

SELECT * FROM vw_cancelled_invoices
