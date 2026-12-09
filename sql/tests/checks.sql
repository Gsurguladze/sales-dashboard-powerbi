-- Data tests for the reporting layer. Run with sqlcmd -b: any failed check
-- raises an error, so the setup script and CI stop with a non-zero exit code.
USE SalesDemo;
GO
SET NOCOUNT ON;
DECLARE @r TABLE (id int IDENTITY, check_name nvarchar(80), passed bit, detail nvarchar(200));
DECLARE @a decimal(18, 2), @b decimal(18, 2), @n int, @m int;

-- 1. Revenue in the reporting view equals invoiced order lines in the ERP tables, to the cent.
SELECT @a = SUM(ROUND(l.quantity * l.unit_price * (1 - l.discount_pct), 2))
FROM erp.sales_order o JOIN erp.sales_order_line l ON l.order_id = o.order_id
WHERE o.status = 'invoiced';
SELECT @b = SUM([Net Amount]) FROM rpt.fact_sales;
INSERT @r SELECT N'Net revenue reconciles with the ERP tables', IIF(@a = @b, 1, 0),
                 CONCAT(N'erp ', FORMAT(@a, 'N2', 'en-US'), N' / rpt ', FORMAT(@b, 'N2', 'en-US'));

-- 2. Open and cancelled orders never reach the report.
SELECT @n = COUNT(*) FROM rpt.fact_sales f JOIN erp.sales_order o ON o.order_no = f.[Order No]
WHERE o.status <> 'invoiced';
SELECT @m = COUNT(*) FROM erp.sales_order WHERE status <> 'invoiced';
INSERT @r SELECT N'Open and cancelled orders are excluded', IIF(@n = 0 AND @m > 0, 1, 0),
                 CONCAT(@m, N' non-invoiced orders in erp, ', @n, N' in rpt');

-- 3. Every fact row finds its dimension rows (no blank members in Power BI).
--    The date view is copied once first; probing a computed view per row is slow.
DROP TABLE IF EXISTS #dates;
SELECT [Date] INTO #dates FROM rpt.dim_date;
CREATE UNIQUE CLUSTERED INDEX ix ON #dates ([Date]);
SELECT @n = COUNT(*) FROM rpt.fact_sales f
WHERE NOT EXISTS (SELECT 1 FROM rpt.dim_customer d WHERE d.[Customer Key] = f.[Customer Key])
   OR NOT EXISTS (SELECT 1 FROM rpt.dim_product  d WHERE d.[Product Key]  = f.[Product Key])
   OR NOT EXISTS (SELECT 1 FROM rpt.dim_region   d WHERE d.[Region Key]   = f.[Region Key])
   OR NOT EXISTS (SELECT 1 FROM #dates         d WHERE d.[Date]         = f.[Invoice Date]);
INSERT @r SELECT N'No orphan keys in fact_sales', IIF(@n = 0, 1, 0), CONCAT(@n, N' orphan rows');

SELECT @n = COUNT(*) FROM rpt.fact_target t
WHERE NOT EXISTS (SELECT 1 FROM rpt.dim_region d WHERE d.[Region Key] = t.[Region Key])
   OR NOT EXISTS (SELECT 1 FROM #dates       d WHERE d.[Date]       = t.[Month Start]);
INSERT @r SELECT N'No orphan keys in fact_target', IIF(@n = 0, 1, 0), CONCAT(@n, N' orphan rows');

-- 4. Dimension keys are unique (one side of each relationship).
SELECT @n = (SELECT COUNT(*) - COUNT(DISTINCT [Customer Key]) FROM rpt.dim_customer)
          + (SELECT COUNT(*) - COUNT(DISTINCT [Product Key])  FROM rpt.dim_product)
          + (SELECT COUNT(*) - COUNT(DISTINCT [Region Key])   FROM rpt.dim_region)
          + (SELECT COUNT(*) - COUNT(DISTINCT [Date])         FROM rpt.dim_date);
INSERT @r SELECT N'Dimension keys are unique', IIF(@n = 0, 1, 0), CONCAT(@n, N' duplicate keys');

-- 5. The date table has no gaps and covers whole years (needed for time intelligence).
SELECT @n = COUNT(*), @m = DATEDIFF(day, MIN([Date]), MAX([Date])) + 1 FROM rpt.dim_date;
INSERT @r SELECT N'Date table is continuous, whole years', IIF(@n = @m
                 AND (SELECT MONTH(MIN([Date])) * 100 + DAY(MIN([Date])) FROM rpt.dim_date) = 101
                 AND (SELECT MONTH(MAX([Date])) * 100 + DAY(MAX([Date])) FROM rpt.dim_date) = 1231, 1, 0),
                 CONCAT(@n, N' days');

-- 6. One target per region and month, none negative.
SELECT @n = COUNT(*) FROM rpt.fact_target;
SELECT @m = (SELECT COUNT(*) FROM rpt.dim_region) * (SELECT COUNT(DISTINCT [Month Start]) FROM rpt.fact_target);
INSERT @r SELECT N'Target grid is complete', IIF(@n = @m AND NOT EXISTS (SELECT 1 FROM rpt.fact_target WHERE [Target Amount] < 0), 1, 0),
                 CONCAT(@n, N' rows, expected ', @m);

-- 7. Plausibility: overall gross margin between 10% and 60%, every month has sales.
SELECT @a = SUM([Net Amount]), @b = SUM([Cost Amount]) FROM rpt.fact_sales;
INSERT @r SELECT N'Gross margin is plausible', IIF((@a - @b) / @a BETWEEN 0.10 AND 0.60, 1, 0),
                 CONCAT(FORMAT((@a - @b) / @a, 'P1', 'en-US'), N' gross margin');
SELECT @n = COUNT(*) FROM (SELECT DISTINCT YEAR([Invoice Date]) * 100 + MONTH([Invoice Date]) AS ym FROM rpt.fact_sales) x;
SELECT @m = DATEDIFF(month, MIN([Invoice Date]), MAX([Invoice Date])) + 1 FROM rpt.fact_sales;
INSERT @r SELECT N'Every month has sales', IIF(@n = @m, 1, 0), CONCAT(@n, N' of ', @m, N' months');

-- 8. The Power BI login can read the views but not the ERP tables.
DECLARE @view_ok bit = 0, @erp_denied bit = 0;
IF USER_ID(N'report_reader') IS NOT NULL
BEGIN
    EXECUTE AS USER = N'report_reader';
    BEGIN TRY
        SELECT @n = COUNT(*) FROM rpt.dim_region; SET @view_ok = 1;
    END TRY BEGIN CATCH END CATCH;
    BEGIN TRY
        SELECT @n = COUNT(*) FROM erp.customer;
    END TRY BEGIN CATCH SET @erp_denied = 1; END CATCH;
    REVERT;
END;
INSERT @r SELECT N'report_reader: views yes, ERP tables no', IIF(@view_ok = 1 AND @erp_denied = 1, 1, 0),
                 CONCAT(N'views readable=', @view_ok, N', erp denied=', @erp_denied);

DECLARE @line nvarchar(300);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT CONCAT(IIF(passed = 1, N'PASS  ', N'FAIL  '), check_name, N'  (', detail, N')') FROM @r ORDER BY id;
OPEN cur; FETCH NEXT FROM cur INTO @line;
WHILE @@FETCH_STATUS = 0 BEGIN PRINT @line; FETCH NEXT FROM cur INTO @line; END;
CLOSE cur; DEALLOCATE cur;

SELECT @n = COUNT(*) FROM @r WHERE passed = 0;
SELECT @m = COUNT(*) FROM @r;
IF @n > 0
    RAISERROR (N'%d of %d checks failed', 16, 1, @n, @m);
ELSE
    PRINT CONCAT(@m, N' checks passed');
GO
