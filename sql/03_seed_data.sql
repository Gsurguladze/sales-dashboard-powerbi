-- Fills the erp tables with a FICTIONAL wholesale business:
-- a supplier of coffee, tea and café supplies to cafés, restaurants, hotels,
-- offices and bakeries in Germany and Austria, Jan 2024 to Nov 2026.
--
-- Deterministic: every "random" choice comes from util.rnd (a hash of fixed
-- inputs), so each run produces exactly the same data and the same totals.
--
-- Patterns built in on purpose, so the dashboard has something to find:
--   * seasonality (summer and December peaks);
--   * Germany grows every year; Austria shrinks in 2026 and misses its target;
--   * purchase costs rose faster than selling prices, so gross margin falls;
--   * a 2026 discount promotion on plant-based milk squeezes that group's margin;
--   * about 10% of customers stop ordering; 2% of orders are cancelled;
--     orders from the last days are still open (not invoiced).
USE SalesDemo;
GO
SET NOCOUNT ON;
GO
CREATE OR ALTER FUNCTION util.rnd (@a int, @b int, @salt int)
RETURNS float
WITH SCHEMABINDING
AS
BEGIN
    -- First 4 bytes of a SHA-256 hash, scaled to [0, 1).
    RETURN CAST(CAST(SUBSTRING(HASHBYTES('SHA2_256', CONCAT(@a, '|', @b, '|', @salt)), 1, 4) AS bigint) AS float)
           / 4294967296.0;
END;
GO

DELETE erp.sales_order_line; DELETE erp.sales_order; DELETE erp.sales_target;
DELETE erp.customer; DELETE erp.product; DELETE erp.product_group; DELETE erp.sales_rep; DELETE erp.region;

INSERT erp.region (region_id, region_code, region_name, country) VALUES
    (1, 'DE-N', N'Germany North', N'Germany'),
    (2, 'DE-S', N'Germany South', N'Germany'),
    (3, 'DE-W', N'Germany West',  N'Germany'),
    (4, 'DE-E', N'Germany East',  N'Germany'),
    (5, 'AT',   N'Austria',       N'Austria');

INSERT erp.sales_rep (rep_id, rep_name, region_id) VALUES
    (1, N'Anna Becker', 1), (2, N'Jonas Weber', 2), (3, N'Lea Schmid', 2), (4, N'Felix Wagner', 3),
    (5, N'Marie Koch', 3),  (6, N'Paul Richter', 4), (7, N'Sophie Gruber', 5), (8, N'Elias Huber', 5);

INSERT erp.product_group (group_id, group_name) VALUES
    (1, N'Coffee beans'), (2, N'Tea'), (3, N'Plant-based milk'),
    (4, N'Cups & packaging'), (5, N'Cleaning & care'), (6, N'Machine parts');

INSERT erp.product (product_id, sku, product_name, group_id, list_price, unit_cost) VALUES
    ( 1, 'CB-001', N'Espresso blend 1 kg',              1,  24.90,  15.80),
    ( 2, 'CB-002', N'Crema blend 1 kg',                 1,  22.50,  14.40),
    ( 3, 'CB-003', N'Single origin Brazil 1 kg',        1,  27.90,  17.90),
    ( 4, 'CB-004', N'Single origin Ethiopia 1 kg',      1,  31.50,  20.30),
    ( 5, 'CB-005', N'Decaf blend 1 kg',                 1,  26.40,  17.10),
    ( 6, 'CB-006', N'Filter blend 1 kg',                1,  19.80,  12.60),
    ( 7, 'CB-007', N'Espresso blend 6 kg',              1, 139.00,  89.00),
    ( 8, 'TE-001', N'Black tea, 100 bags',              2,   8.90,   4.80),
    ( 9, 'TE-002', N'Green tea, 100 bags',              2,   9.40,   5.10),
    (10, 'TE-003', N'Peppermint, 100 bags',             2,   8.20,   4.40),
    (11, 'TE-004', N'Chamomile, 100 bags',              2,   8.20,   4.50),
    (12, 'TE-005', N'Chai spice, loose 500 g',          2,  14.60,   7.90),
    (13, 'TE-006', N'Earl grey, loose 500 g',           2,  13.90,   7.40),
    (14, 'TE-007', N'Fruit tea, 100 bags',              2,   8.60,   4.70),
    (15, 'PM-001', N'Oat drink barista, 12 x 1 l',      3,  27.60,  22.10),
    (16, 'PM-002', N'Soy drink barista, 12 x 1 l',      3,  25.20,  20.30),
    (17, 'PM-003', N'Almond drink barista, 12 x 1 l',   3,  32.40,  25.80),
    (18, 'PM-004', N'Coconut drink, 12 x 1 l',          3,  30.90,  24.70),
    (19, 'PM-005', N'Oat drink light, 12 x 1 l',        3,  24.80,  19.90),
    (20, 'PM-006', N'Pea drink barista, 12 x 1 l',      3,  29.70,  23.90),
    (21, 'PM-007', N'Oat cream, 12 x 200 ml',           3,  16.80,  13.30),
    (22, 'CP-001', N'Paper cup 8 oz, 1000 pcs',         4,  54.00,  38.90),
    (23, 'CP-002', N'Paper cup 12 oz, 1000 pcs',        4,  62.00,  44.60),
    (24, 'CP-003', N'Lid 8 oz, 1000 pcs',               4,  29.50,  21.20),
    (25, 'CP-004', N'Lid 12 oz, 1000 pcs',              4,  32.00,  23.00),
    (26, 'CP-005', N'Cup carrier, 300 pcs',             4,  36.50,  26.30),
    (27, 'CP-006', N'Wooden stirrer, 5000 pcs',         4,  18.90,  13.60),
    (28, 'CP-007', N'Napkins, 4000 pcs',                4,  41.00,  29.50),
    (29, 'CC-001', N'Espresso machine cleaner, 1 kg',   5,  18.40,  10.70),
    (30, 'CC-002', N'Descaler, 1 l',                    5,  12.90,   7.50),
    (31, 'CC-003', N'Milk system cleaner, 1 l',         5,  15.60,   9.00),
    (32, 'CC-004', N'Grinder cleaner, 430 g',           5,  21.90,  12.70),
    (33, 'CC-005', N'Cleaning tablets, 100 pcs',        5,  24.50,  14.20),
    (34, 'CC-006', N'Group head brush',                 5,   9.80,   5.70),
    (35, 'CC-007', N'Microfibre cloths, 10 pcs',        5,  11.20,   6.50),
    (36, 'MP-001', N'Group gasket 8.5 mm',              6,   6.40,   3.10),
    (37, 'MP-002', N'Shower screen 58 mm',              6,   9.90,   4.90),
    (38, 'MP-003', N'Portafilter basket, double',       6,  14.50,   7.20),
    (39, 'MP-004', N'Steam wand tip, 4 holes',          6,  12.80,   6.40),
    (40, 'MP-005', N'Water filter cartridge',           6,  49.00,  25.50),
    (41, 'MP-006', N'Grinder burr set 64 mm',           6,  89.00,  44.00),
    (42, 'MP-007', N'Pressure gauge',                   6,  39.00,  19.50);

-- 420 customers with invented names (syllable pairs, not real businesses).
WITH n AS (
    SELECT TOP (420) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
), r AS (
    SELECT i,
           util.rnd(i, 0, 11) AS r_region, util.rnd(i, 0, 12) AS r_seg,  util.rnd(i, 0, 13) AS r_city,
           util.rnd(i, 0, 14) AS r_pre,    util.rnd(i, 0, 15) AS r_suf,  util.rnd(i, 0, 16) AS r_disc,
           util.rnd(i, 0, 17) AS r_start,  util.rnd(i, 0, 18) AS r_churn, util.rnd(i, 0, 19) AS r_rep,
           util.rnd(i, 0, 20) AS r_close
    FROM n
), c AS (
    SELECT r.*,
           CASE WHEN r_region < 0.22 THEN 1 WHEN r_region < 0.48 THEN 2 WHEN r_region < 0.72 THEN 3
                WHEN r_region < 0.86 THEN 4 ELSE 5 END AS region_id,
           CASE WHEN r_seg < 0.35 THEN N'Café' WHEN r_seg < 0.55 THEN N'Restaurant' WHEN r_seg < 0.70 THEN N'Hotel'
                WHEN r_seg < 0.90 THEN N'Office' ELSE N'Bakery' END AS segment,
           CONCAT(CHOOSE(CAST(r_pre * 12 AS int) + 1, N'Vel', N'Kas', N'Orl', N'Wend', N'Mir', N'Tal',
                                                      N'Bren', N'Lum', N'Fen', N'Gar', N'Ister', N'Quel'),
                  CHOOSE(CAST(r_suf * 10 AS int) + 1, N'mora', N'trel', N'enhof', N'lach', N'beck',
                                                      N'dorn', N'wick', N'sten', N'feld', N'au')) AS core,
           CASE WHEN r_start < 0.85 THEN DATEADD(day, CAST(r_start / 0.85 * 80 AS int), '2024-01-01')
                ELSE DATEADD(day, CAST((r_start - 0.85) / 0.15 * 990 AS int), '2024-03-15') END AS first_order_date
    FROM r
)
INSERT erp.customer (customer_id, customer_no, customer_name, segment, city, region_id, rep_id,
                     discount_pct, first_order_date, closed_date)
SELECT i,
       CONCAT('C-', 1000 + i),
       CASE segment WHEN N'Office' THEN CONCAT(core, N' GmbH') WHEN N'Bakery' THEN CONCAT(N'Bäckerei ', core)
                    ELSE CONCAT(segment, N' ', core) END,
       segment,
       CASE region_id
           WHEN 1 THEN CHOOSE(CAST(r_city * 5 AS int) + 1, N'Hamburg', N'Bremen', N'Kiel', N'Hannover', N'Lübeck')
           WHEN 2 THEN CHOOSE(CAST(r_city * 5 AS int) + 1, N'München', N'Augsburg', N'Regensburg', N'Stuttgart', N'Nürnberg')
           WHEN 3 THEN CHOOSE(CAST(r_city * 5 AS int) + 1, N'Köln', N'Düsseldorf', N'Essen', N'Bonn', N'Dortmund')
           WHEN 4 THEN CHOOSE(CAST(r_city * 5 AS int) + 1, N'Berlin', N'Leipzig', N'Dresden', N'Potsdam', N'Erfurt')
           ELSE        CHOOSE(CAST(r_city * 5 AS int) + 1, N'Wien', N'Graz', N'Salzburg', N'Linz', N'Innsbruck')
       END,
       region_id,
       CASE region_id WHEN 1 THEN 1 WHEN 2 THEN 2 + CAST(r_rep * 2 AS int) WHEN 3 THEN 4 + CAST(r_rep * 2 AS int)
                      WHEN 4 THEN 6 ELSE 7 + CAST(r_rep * 2 AS int) END,
       CASE WHEN r_disc < 0.45 THEN 0 WHEN r_disc < 0.75 THEN 0.02 WHEN r_disc < 0.92 THEN 0.05 ELSE 0.08 END,
       first_order_date,
       CASE WHEN r_churn < 0.10 AND DATEADD(day, 180 + CAST(r_close * 600 AS int), first_order_date) < '2026-11-01'
            THEN DATEADD(day, 180 + CAST(r_close * 600 AS int), first_order_date) END
FROM c;

-- Orders: each customer may order once per week (week 0 = Mon 1 Jan 2024, week 151 = Mon 23 Nov 2026).
DROP TABLE IF EXISTS #ord;
WITH w AS (
    SELECT TOP (152) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS w FROM sys.all_objects
), cand AS (
    SELECT c.customer_id, c.segment, c.region_id, c.first_order_date, c.closed_date, w.w,
           DATEADD(day, w.w * 7 + CAST(util.rnd(c.customer_id, w.w, 21) * 5 AS int), CAST('2024-01-01' AS date)) AS order_date
    FROM erp.customer c CROSS JOIN w
), p AS (
    SELECT cand.*,
           CASE segment WHEN N'Café' THEN 0.70 WHEN N'Restaurant' THEN 0.50 WHEN N'Hotel' THEN 0.55
                        WHEN N'Office' THEN 0.28 ELSE 0.65 END
         * CHOOSE(MONTH(order_date), 0.86, 0.88, 0.95, 1.00, 1.05, 1.08, 1.10, 1.04, 1.00, 1.00, 1.02, 1.12)
         * CASE WHEN region_id = 5 THEN CHOOSE(YEAR(order_date) - 2023, 1.00, 1.02, 0.94)
                ELSE CHOOSE(YEAR(order_date) - 2023, 0.95, 1.00, 1.07) END AS prob
    FROM cand
)
SELECT ROW_NUMBER() OVER (ORDER BY order_date, customer_id) AS order_id, customer_id, segment, order_date
INTO #ord
FROM p
WHERE util.rnd(customer_id, w, 22) < prob
  AND order_date >= first_order_date
  AND (closed_date IS NULL OR order_date < closed_date)
  AND order_date <= '2026-11-30';

INSERT erp.sales_order (order_id, order_no, customer_id, order_date, invoice_date, status)
SELECT order_id,
       CONCAT('SO-', RIGHT(CONCAT('000000', order_id), 6)),
       customer_id,
       order_date,
       CASE WHEN order_date > '2026-11-25' OR util.rnd(order_id, 0, 23) < 0.02 THEN NULL
            ELSE DATEADD(day, CAST(util.rnd(order_id, 0, 24) * 3 AS int), order_date) END,
       CASE WHEN order_date > '2026-11-25' THEN 'open'
            WHEN util.rnd(order_id, 0, 23) < 0.02 THEN 'cancelled'
            ELSE 'invoiced' END
FROM #ord;

-- Order lines: 1 to 6 per order; product group weighted (coffee most, parts least).
WITH k AS (
    SELECT TOP (6) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS k FROM sys.all_objects
), o AS (
    SELECT o.order_id, o.order_date, YEAR(o.order_date) AS yr, c.segment, c.customer_id, c.discount_pct,
           1 + CAST(util.rnd(o.order_id, 0, 25) * CASE c.segment WHEN N'Hotel' THEN 6 WHEN N'Office' THEN 3
                                                                  WHEN N'Bakery' THEN 4 ELSE 5 END AS int) AS lines,
           CASE c.segment WHEN N'Hotel' THEN 1.6 WHEN N'Restaurant' THEN 1.2 WHEN N'Bakery' THEN 0.9
                          WHEN N'Office' THEN 0.7 ELSE 1.0 END
         * (0.6 + util.rnd(c.customer_id, 0, 27) * 0.9) AS size
    FROM #ord o JOIN erp.customer c ON c.customer_id = o.customer_id
), l AS (
    SELECT o.*, k.k,
           util.rnd(o.order_id, k.k, 31) AS r_group, util.rnd(o.order_id, k.k, 32) AS r_prod,
           util.rnd(o.order_id, k.k, 33) AS r_qty
    FROM o JOIN k ON k.k <= o.lines
), g AS (
    SELECT l.*,
           CASE WHEN r_group < 0.30 THEN 1 WHEN r_group < 0.42 THEN 2 WHEN r_group < 0.62 THEN 3
                WHEN r_group < 0.80 THEN 4 WHEN r_group < 0.92 THEN 5 ELSE 6 END AS group_id
    FROM l
)
INSERT erp.sales_order_line (order_id, line_no, product_id, quantity, unit_price, discount_pct, unit_cost)
SELECT g.order_id,
       g.k,
       (g.group_id - 1) * 7 + 1 + CAST(g.r_prod * 7 AS int),
       q.quantity,
       ROUND(p.list_price * CHOOSE(g.yr - 2023, 0.93, 0.97, 1.00), 2),
       g.discount_pct + CASE WHEN g.group_id = 3 AND g.yr = 2026 THEN 0.05 ELSE 0 END,
       ROUND(p.unit_cost * CHOOSE(g.yr - 2023, 0.90, 0.95, 1.00), 2)
FROM g
JOIN erp.product p ON p.product_id = (g.group_id - 1) * 7 + 1 + CAST(g.r_prod * 7 AS int)
CROSS APPLY (SELECT CASE WHEN v < 1 THEN 1 ELSE v END AS quantity
             FROM (SELECT CAST(ROUND((1 + CAST(g.r_qty * CHOOSE(g.group_id, 12, 6, 8, 4, 4, 2) AS int))
                                     * g.size * CHOOSE(g.yr - 2023, 1.00, 1.00, 1.02), 0) AS int) AS v) x) q;

-- Monthly targets per region: 2024 = close to actual; later years = same month last year + 10%.
WITH m AS (
    SELECT TOP (36) DATEADD(month, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, CAST('2024-01-01' AS date)) AS month_start
    FROM sys.all_objects
), actual AS (
    SELECT c.region_id, DATEFROMPARTS(YEAR(o.invoice_date), MONTH(o.invoice_date), 1) AS month_start,
           SUM(ROUND(l.quantity * l.unit_price * (1 - l.discount_pct), 2)) AS revenue
    FROM erp.sales_order o
    JOIN erp.sales_order_line l ON l.order_id = o.order_id
    JOIN erp.customer c ON c.customer_id = o.customer_id
    WHERE o.status = 'invoiced'
    GROUP BY c.region_id, DATEFROMPARTS(YEAR(o.invoice_date), MONTH(o.invoice_date), 1)
)
INSERT erp.sales_target (region_id, month_start, target_amount)
SELECT r.region_id, m.month_start,
       CASE WHEN YEAR(m.month_start) = 2024
            THEN ROUND(ISNULL(a0.revenue, 0) * (0.96 + util.rnd(r.region_id, MONTH(m.month_start), 41) * 0.08), -3)
            ELSE ROUND(ISNULL(a1.revenue, 0) * 1.10, -3) END
FROM erp.region r
CROSS JOIN m
LEFT JOIN actual a0 ON a0.region_id = r.region_id AND a0.month_start = m.month_start
LEFT JOIN actual a1 ON a1.region_id = r.region_id AND a1.month_start = DATEADD(year, -1, m.month_start);

SELECT (SELECT COUNT(*) FROM erp.customer) AS customers,
       (SELECT COUNT(*) FROM erp.sales_order) AS orders,
       (SELECT COUNT(*) FROM erp.sales_order_line) AS order_lines,
       (SELECT COUNT(*) FROM erp.sales_target) AS target_rows;
GO
