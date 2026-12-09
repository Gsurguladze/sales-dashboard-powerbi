-- Reporting layer: a star schema of views that Power BI imports.
-- Business rules live here, in one place, not in the report:
--   * revenue = invoiced order lines only (open and cancelled orders are excluded);
--   * revenue is booked on the invoice date;
--   * net amount = quantity x unit price x (1 - discount), rounded to cents per line.
-- Column names are the names users see in Power BI.
USE SalesDemo;
GO
CREATE OR ALTER VIEW rpt.dim_date AS
WITH bounds AS (
    SELECT DATEFROMPARTS(YEAR(MIN(o.invoice_date)), 1, 1) AS d0,
           DATEFROMPARTS(YEAR((SELECT MAX(month_start) FROM erp.sales_target)), 12, 31) AS d1
    FROM erp.sales_order o
    WHERE o.status = 'invoiced'
), n AS (
    SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
), d AS (
    SELECT DATEADD(day, n.i, b.d0) AS [Date]
    FROM bounds b JOIN n ON n.i <= DATEDIFF(day, b.d0, b.d1)
)
SELECT [Date],
       YEAR([Date])                                        AS [Year],
       CONCAT('Q', DATEPART(quarter, [Date]))              AS [Quarter],
       MONTH([Date])                                       AS [Month No],
       CHOOSE(MONTH([Date]), 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                             'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec') AS [Month],
       CONVERT(char(7), [Date], 126)                       AS [Year Month],      -- e.g. 2026-11
       YEAR([Date]) * 100 + MONTH([Date])                  AS [Year Month No],
       DATEFROMPARTS(YEAR([Date]), MONTH([Date]), 1)       AS [Month Start],
       DATEPART(iso_week, [Date])                          AS [ISO Week],
       DATEDIFF(day, '19000101', [Date]) % 7 + 1           AS [Weekday No]       -- 1 = Monday, any server language
FROM d;
GO
CREATE OR ALTER VIEW rpt.dim_region AS
SELECT region_id   AS [Region Key],
       region_name AS [Region],
       country     AS [Country]
FROM erp.region;
GO
CREATE OR ALTER VIEW rpt.dim_customer AS
SELECT c.customer_id      AS [Customer Key],
       c.customer_no      AS [Customer No],
       c.customer_name    AS [Customer],
       c.segment          AS [Segment],
       c.city             AS [City],
       s.rep_name         AS [Sales Rep],
       c.discount_pct     AS [Standard Discount],
       c.first_order_date AS [First Order],
       c.closed_date      AS [Closed On],
       CASE WHEN c.closed_date IS NULL THEN 'Active' ELSE 'Closed' END AS [Customer Status]
FROM erp.customer c
JOIN erp.sales_rep s ON s.rep_id = c.rep_id;
GO
CREATE OR ALTER VIEW rpt.dim_product AS
SELECT p.product_id   AS [Product Key],
       p.sku          AS [SKU],
       p.product_name AS [Product],
       g.group_name   AS [Product Group]
FROM erp.product p
JOIN erp.product_group g ON g.group_id = p.group_id;
GO
CREATE OR ALTER VIEW rpt.fact_sales AS
SELECT o.invoice_date AS [Invoice Date],
       o.order_no     AS [Order No],
       l.line_no      AS [Line No],
       o.customer_id  AS [Customer Key],
       l.product_id   AS [Product Key],
       c.region_id    AS [Region Key],
       l.quantity     AS [Quantity],
       CAST(ROUND(l.quantity * l.unit_price * (1 - l.discount_pct), 2) AS decimal(12, 2)) AS [Net Amount],
       CAST(ROUND(l.quantity * l.unit_price * l.discount_pct, 2)       AS decimal(12, 2)) AS [Discount Amount],
       CAST(ROUND(l.quantity * l.unit_cost, 2)                         AS decimal(12, 2)) AS [Cost Amount]
FROM erp.sales_order o
JOIN erp.sales_order_line l ON l.order_id = o.order_id
JOIN erp.customer c         ON c.customer_id = o.customer_id
WHERE o.status = 'invoiced';
GO
CREATE OR ALTER VIEW rpt.fact_target AS
SELECT month_start   AS [Month Start],
       region_id     AS [Region Key],
       target_amount AS [Target Amount]
FROM erp.sales_target;
GO
