-- =============================================================================
--   NORTHWIND SQL PORTFOLIO | By SADISU RAHMA TOOSIMLE
--   Database: Northwind | Platform: SQL Server (SSMS)
--   Demonstrates: Querying, Analytics, Modeling, Optimization
-- =============================================================================


-- =============================================================================
-- QUERY 1 | Customer Lifetime Value
-- =============================================================================
/*
   WHAT THIS DOES:
   Calculates how much money each customer has spent in total across all their
   orders, and how many orders they have placed.

   WHY IT MATTERS:
   Not all customers are equal. This query helps the business identify its
   highest-value customers so they can be prioritised for loyalty rewards,
   special offers, or dedicated account management. It is one of the most
   common business metrics in sales analytics.

   HOW IT WORKS:
   We connect three tables — Customers, Orders, and Order Details — using JOINs.
   Then we multiply unit price by quantity and apply the discount to get the true
   revenue per line item. We SUM all of that up per customer and sort from
   highest to lowest.
*/
SELECT
    c.CustomerID,
    c.CompanyName,
    c.Country,
    COUNT(DISTINCT o.OrderID)                                                   AS TotalOrders,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS TotalRevenue
FROM Customers c
JOIN Orders o           ON c.CustomerID = o.CustomerID
JOIN [Order Details] od ON o.OrderID    = od.OrderID
GROUP BY c.CustomerID, c.CompanyName, c.Country
ORDER BY TotalRevenue DESC;


-- =============================================================================
-- QUERY 2 | Monthly Revenue Trend (1996–1998)
-- =============================================================================
/*
   WHAT THIS DOES:
   Breaks down total revenue by year and month, showing how the business
   performed across time.

   WHY IT MATTERS:
   A company needs to track whether it is growing. This query reveals seasonal
   patterns, strong months, and any dips that need investigation. It is the
   foundation of any time-series business report.

   HOW IT WORKS:
   We extract the year and month from each order date using YEAR() and MONTH(),
   then aggregate revenue for each period. The result is sorted chronologically
   so trends are easy to read.
*/
SELECT
    YEAR(o.OrderDate)  AS OrderYear,
    MONTH(o.OrderDate) AS OrderMonth,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS MonthlyRevenue
FROM Orders o
JOIN [Order Details] od ON o.OrderID = od.OrderID
GROUP BY YEAR(o.OrderDate), MONTH(o.OrderDate)
ORDER BY OrderYear, OrderMonth;


-- =============================================================================
-- QUERY 3 | Top 10 Best-Selling Products by Revenue
-- =============================================================================
/*
   WHAT THIS DOES:
   Finds the 10 products that have generated the most revenue, along with how
   many units were sold and which category each product belongs to.

   WHY IT MATTERS:
   Knowing your best sellers helps with inventory decisions, marketing focus,
   and supplier negotiations. If a product is selling well, you want it in
   stock at all times. If it is underperforming, it may need promotion or
   removal.

   HOW IT WORKS:
   We join Order Details to Products and Categories, calculate revenue per
   product (accounting for discounts), and use TOP 10 with ORDER BY Revenue
   to return only the highest earners.
*/
SELECT TOP 10
    p.ProductName,
    c.CategoryName,
    SUM(od.Quantity)                                                            AS UnitsSold,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS Revenue
FROM [Order Details] od
JOIN Products   p ON od.ProductID = p.ProductID
JOIN Categories c ON p.CategoryID = c.CategoryID
GROUP BY p.ProductName, c.CategoryName
ORDER BY Revenue DESC;


-- =============================================================================
-- QUERY 4 | Employee Sales Performance
-- =============================================================================
/*
   WHAT THIS DOES:
   Shows how many orders each employee has handled and how much total revenue
   they have generated, giving a clear picture of individual performance.

   WHY IT MATTERS:
   In a sales-driven company, understanding who your top performers are is
   critical for recognition, promotions, commission calculations, and training
   decisions. It also highlights if workload is unevenly distributed.

   HOW IT WORKS:
   We join Employees to Orders to Order Details, group by each employee, and
   aggregate their order count and revenue. Sorted by revenue to show the
   ranking from best to lowest performer.
*/
SELECT
    e.EmployeeID,
    e.FirstName + ' ' + e.LastName                                             AS EmployeeName,
    e.Title,
    COUNT(DISTINCT o.OrderID)                                                  AS OrdersHandled,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS RevenueGenerated
FROM Employees e
JOIN Orders o           ON e.EmployeeID = o.EmployeeID
JOIN [Order Details] od ON o.OrderID    = od.OrderID
GROUP BY e.EmployeeID, e.FirstName, e.LastName, e.Title
ORDER BY RevenueGenerated DESC;


-- =============================================================================
-- QUERY 5 | Category Revenue Share (%)
-- =============================================================================
/*
   WHAT THIS DOES:
   Shows how much revenue each product category contributes, both in absolute
   value and as a percentage of the company's total revenue.

   WHY IT MATTERS:
   This helps leadership understand which parts of the business carry the most
   weight. A category bringing in 40% of revenue deserves more attention than
   one contributing 5%. It guides budget allocation and strategic focus.

   HOW IT WORKS:
   We calculate revenue per category using SUM, then use a window function —
   SUM() OVER() — to get the grand total across all categories. Dividing one
   by the other and multiplying by 100 gives the percentage share per category.
*/
SELECT
    c.CategoryName,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS Revenue,
    CAST(
        100.0 * SUM(od.UnitPrice * od.Quantity * (1 - od.Discount))
              / SUM(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount))) OVER ()
    AS DECIMAL(5,2))                                                            AS RevenueSharePct
FROM [Order Details] od
JOIN Products   p ON od.ProductID = p.ProductID
JOIN Categories c ON p.CategoryID = c.CategoryID
GROUP BY c.CategoryName
ORDER BY Revenue DESC;


-- =============================================================================
-- QUERY 6 | RFM Customer Segmentation
-- =============================================================================
/*
   WHAT THIS DOES:
   Assigns every customer a segment label — Champions, Loyal Customers,
   At Risk, or Lost — based on three dimensions: how recently they ordered,
   how frequently they order, and how much they spend.

   WHY IT MATTERS:
   RFM (Recency, Frequency, Monetary) is one of the most widely used
   frameworks in marketing and CRM. It allows the business to treat different
   customers differently — for example, re-engaging "At Risk" customers with
   a discount, or rewarding "Champions" with exclusive offers.

   HOW IT WORKS:
   First CTE (RFM): calculates the three raw scores per customer.
   Second CTE (RFM_Scored): uses NTILE(4) to split customers into four equal
   quartile buckets for each dimension — a score of 4 is best.
   Final SELECT: adds the three scores together and uses a CASE statement to
   assign a segment label based on the combined total.
*/
WITH RFM AS (
    SELECT
        c.CustomerID,
        c.CompanyName,
        DATEDIFF(DAY, MAX(o.OrderDate), '1998-05-06')                          AS Recency,
        COUNT(DISTINCT o.OrderID)                                              AS Frequency,
        CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS Monetary
    FROM Customers c
    JOIN Orders o           ON c.CustomerID = o.CustomerID
    JOIN [Order Details] od ON o.OrderID    = od.OrderID
    GROUP BY c.CustomerID, c.CompanyName
),
RFM_Scored AS (
    SELECT *,
        NTILE(4) OVER (ORDER BY Recency   ASC)  AS R_Score,
        NTILE(4) OVER (ORDER BY Frequency DESC) AS F_Score,
        NTILE(4) OVER (ORDER BY Monetary  DESC) AS M_Score
    FROM RFM
)
SELECT
    CustomerID,
    CompanyName,
    Recency,
    Frequency,
    Monetary,
    R_Score,
    F_Score,
    M_Score,
    (R_Score + F_Score + M_Score) AS RFM_Total,
    CASE
        WHEN (R_Score + F_Score + M_Score) >= 10 THEN 'Champions'
        WHEN (R_Score + F_Score + M_Score) >= 7  THEN 'Loyal Customers'
        WHEN (R_Score + F_Score + M_Score) >= 5  THEN 'At Risk'
        ELSE                                           'Lost'
    END                           AS CustomerSegment
FROM RFM_Scored
ORDER BY RFM_Total DESC;


-- =============================================================================
-- QUERY 7 | Month-over-Month Revenue Growth using LAG()
-- =============================================================================
/*
   WHAT THIS DOES:
   For each month, shows the revenue, the previous month's revenue, and the
   percentage change between them — the growth rate.

   WHY IT MATTERS:
   Raw revenue numbers tell you how much was made. Growth rate tells you
   whether the business is accelerating or slowing down. This is a key metric
   in any financial review or board presentation.

   HOW IT WORKS:
   The CTE first calculates monthly revenue totals. In the main query, LAG()
   is a window function that looks back at the previous row — in this case the
   previous month's revenue. We then compute the percentage change using the
   standard growth formula: (current - previous) / previous * 100. NULLIF
   prevents a divide-by-zero error if any month had zero revenue.
*/
WITH MonthlyRevenue AS (
    SELECT
        YEAR(o.OrderDate)  AS yr,
        MONTH(o.OrderDate) AS mo,
        CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS Revenue
    FROM Orders o
    JOIN [Order Details] od ON o.OrderID = od.OrderID
    GROUP BY YEAR(o.OrderDate), MONTH(o.OrderDate)
)
SELECT
    yr,
    mo,
    Revenue,
    LAG(Revenue) OVER (ORDER BY yr, mo) AS PrevMonthRevenue,
    CAST(
        100.0 * (Revenue - LAG(Revenue) OVER (ORDER BY yr, mo))
              / NULLIF(LAG(Revenue) OVER (ORDER BY yr, mo), 0)
    AS DECIMAL(5,2))                    AS MoM_GrowthPct
FROM MonthlyRevenue
ORDER BY yr, mo;


-- =============================================================================
-- QUERY 8 | Running Revenue Total per Customer
-- =============================================================================
/*
   WHAT THIS DOES:
   For each customer, shows every order they placed alongside a running
   cumulative total of how much they have spent up to that point in time.

   WHY IT MATTERS:
   A running total shows the journey of a customer relationship. You can see
   exactly when a customer crossed key spending milestones, making it useful
   for loyalty programme thresholds and long-term value tracking.

   HOW IT WORKS:
   SUM() OVER() is a window function that accumulates values row by row.
   PARTITION BY CustomerID resets the running total for each new customer.
   ORDER BY OrderDate ensures the total grows in chronological order.
   ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW instructs SQL to sum
   from the very first row of that customer all the way to the current row.
*/
SELECT
    c.CompanyName,
    o.OrderDate,
    CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS OrderRevenue,
    CAST(
        SUM(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)))
        OVER (PARTITION BY c.CustomerID ORDER BY o.OrderDate
              ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
    AS DECIMAL(10,2))                                                           AS RunningTotal
FROM Customers c
JOIN Orders o           ON c.CustomerID = o.CustomerID
JOIN [Order Details] od ON o.OrderID    = od.OrderID
GROUP BY c.CustomerID, c.CompanyName, o.OrderID, o.OrderDate
ORDER BY c.CompanyName, o.OrderDate;


-- =============================================================================
-- QUERY 9 | Product Rank Within Category (DENSE_RANK)
-- =============================================================================
/*
   WHAT THIS DOES:
   Ranks every product by revenue, but only within its own category — so each
   category gets its own independent #1, #2, #3 ranking.

   WHY IT MATTERS:
   Instead of only knowing the company's top 10 products overall, this shows
   which product leads each individual category. A category manager can
   immediately see which of their products is performing best and which needs
   attention — without being overshadowed by other categories.

   HOW IT WORKS:
   The CTE calculates total revenue per product. DENSE_RANK() is then applied
   with PARTITION BY CategoryName, which means the ranking restarts from 1
   every time the category changes. DENSE_RANK (versus RANK) ensures there are
   no gaps in numbering when two products are tied on revenue.
*/
WITH ProductRevenue AS (
    SELECT
        c.CategoryName,
        p.ProductName,
        CAST(SUM(od.UnitPrice * od.Quantity * (1 - od.Discount)) AS DECIMAL(10,2)) AS Revenue
    FROM [Order Details] od
    JOIN Products   p ON od.ProductID = p.ProductID
    JOIN Categories c ON p.CategoryID = c.CategoryID
    GROUP BY c.CategoryName, p.ProductName
)
SELECT
    CategoryName,
    ProductName,
    Revenue,
    DENSE_RANK() OVER (PARTITION BY CategoryName ORDER BY Revenue DESC) AS RankInCategory
FROM ProductRevenue
ORDER BY CategoryName, RankInCategory;


-- =============================================================================
-- QUERY 10 | Loyal Multi-Year Customers
-- =============================================================================
/*
   WHAT THIS DOES:
   Finds customers who placed at least one order in every single year that
   Northwind has data for (1996, 1997, and 1998).

   WHY IT MATTERS:
   These are the most loyal customers in the entire database — they kept coming
   back year after year. They are prime candidates for VIP treatment, exclusive
   pricing, or long-term contracts.

   HOW IT WORKS:
   The CTE counts how many distinct years each customer placed an order. The
   subquery dynamically counts the total number of years in the dataset (3).
   We filter for customers whose active year count matches that number exactly,
   meaning they ordered in every single year without missing one.
*/
WITH CustomerYears AS (
    SELECT
        CustomerID,
        COUNT(DISTINCT YEAR(OrderDate)) AS YearsActive
    FROM Orders
    GROUP BY CustomerID
)
SELECT
    c.CompanyName,
    c.Country,
    cy.YearsActive
FROM CustomerYears cy
JOIN Customers c ON cy.CustomerID = c.CustomerID
WHERE cy.YearsActive = (SELECT COUNT(DISTINCT YEAR(OrderDate)) FROM Orders)
ORDER BY c.CompanyName;


-- =============================================================================
-- QUERY 11 | Late Shipments Analysis
-- =============================================================================
/*
   WHAT THIS DOES:
   Lists every order that was shipped after its required delivery date, showing
   exactly how many days late it was and which shipping company was responsible.

   WHY IT MATTERS:
   Late deliveries damage customer satisfaction and trust. This query helps
   operations and logistics teams identify which shippers are most reliable,
   flag problem periods, and hold partners accountable using real data.

   HOW IT WORKS:
   We compare ShippedDate to RequiredDate using a simple WHERE filter to catch
   all orders that arrived late. DATEDIFF(DAY) calculates the exact delay in
   days. The dates are formatted cleanly for readability using CAST, CONVERT,
   and FORMAT. Results are sorted with the worst delays at the top.
*/
SELECT
    o.OrderID,
    c.CompanyName                                AS Customer,
    CAST(o.OrderDate AS DATE)                    AS OrderDate,
    CONVERT(DATE, o.RequiredDate)                AS RequiredDate,
    FORMAT(o.ShippedDate, 'yyyy-MM-dd')          AS ShippedDate,
    DATEDIFF(DAY, o.RequiredDate, o.ShippedDate) AS DaysLate,
    s.CompanyName                                AS Shipper
FROM Orders o
JOIN Customers c ON o.CustomerID = o.CustomerID
JOIN Shippers  s ON o.ShipVia    = s.ShipperID
WHERE o.ShippedDate > o.RequiredDate
ORDER BY DaysLate DESC;


-- =============================================================================
-- END OF PORTFOLIO
-- Northwind SQL Portfolio | By SADISU RAHMA TOOSIMLE
-- =============================================================================