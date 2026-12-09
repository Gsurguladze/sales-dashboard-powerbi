-- Source tables, shaped like the sales module of a small ERP.
-- Re-runnable: drops and recreates everything in the erp schema.
USE SalesDemo;
GO
DROP TABLE IF EXISTS erp.sales_order_line, erp.sales_order, erp.sales_target,
                     erp.customer, erp.product, erp.product_group, erp.sales_rep, erp.region;
GO
CREATE TABLE erp.region (
    region_id     tinyint       NOT NULL PRIMARY KEY,
    region_code   varchar(10)   NOT NULL UNIQUE,
    region_name   nvarchar(50)  NOT NULL,
    country       nvarchar(30)  NOT NULL
);

CREATE TABLE erp.sales_rep (
    rep_id        smallint      NOT NULL PRIMARY KEY,
    rep_name      nvarchar(60)  NOT NULL,
    region_id     tinyint       NOT NULL REFERENCES erp.region (region_id)
);

CREATE TABLE erp.product_group (
    group_id      tinyint       NOT NULL PRIMARY KEY,
    group_name    nvarchar(40)  NOT NULL UNIQUE
);

CREATE TABLE erp.product (
    product_id    int           NOT NULL PRIMARY KEY,
    sku           varchar(12)   NOT NULL UNIQUE,
    product_name  nvarchar(80)  NOT NULL,
    group_id      tinyint       NOT NULL REFERENCES erp.product_group (group_id),
    list_price    decimal(10,2) NOT NULL CHECK (list_price > 0),   -- current (2026) price
    unit_cost     decimal(10,2) NOT NULL CHECK (unit_cost > 0)     -- current (2026) cost
);

CREATE TABLE erp.customer (
    customer_id      int           NOT NULL PRIMARY KEY,
    customer_no      varchar(10)   NOT NULL UNIQUE,
    customer_name    nvarchar(80)  NOT NULL,
    segment          nvarchar(20)  NOT NULL,
    city             nvarchar(40)  NOT NULL,
    region_id        tinyint       NOT NULL REFERENCES erp.region (region_id),
    rep_id           smallint      NOT NULL REFERENCES erp.sales_rep (rep_id),
    discount_pct     decimal(4,3)  NOT NULL CHECK (discount_pct BETWEEN 0 AND 0.2),
    first_order_date date          NOT NULL,
    closed_date      date          NULL
);

CREATE TABLE erp.sales_order (
    order_id      int           NOT NULL PRIMARY KEY,
    order_no      varchar(12)   NOT NULL UNIQUE,
    customer_id   int           NOT NULL REFERENCES erp.customer (customer_id),
    order_date    date          NOT NULL,
    invoice_date  date          NULL,
    status        varchar(10)   NOT NULL CHECK (status IN ('open', 'invoiced', 'cancelled')),
    CONSTRAINT ck_invoice CHECK ((status = 'invoiced' AND invoice_date >= order_date)
                              OR (status <> 'invoiced' AND invoice_date IS NULL))
);

CREATE TABLE erp.sales_order_line (
    order_id      int           NOT NULL REFERENCES erp.sales_order (order_id),
    line_no       tinyint       NOT NULL,
    product_id    int           NOT NULL REFERENCES erp.product (product_id),
    quantity      int           NOT NULL CHECK (quantity > 0),
    unit_price    decimal(10,2) NOT NULL,
    discount_pct  decimal(4,3)  NOT NULL CHECK (discount_pct BETWEEN 0 AND 0.3),
    unit_cost     decimal(10,2) NOT NULL,
    PRIMARY KEY (order_id, line_no)
);

CREATE TABLE erp.sales_target (
    region_id     tinyint       NOT NULL REFERENCES erp.region (region_id),
    month_start   date          NOT NULL CHECK (DAY(month_start) = 1),
    target_amount decimal(12,2) NOT NULL CHECK (target_amount >= 0),
    PRIMARY KEY (region_id, month_start)
);

CREATE INDEX ix_sales_order_invoice ON erp.sales_order (invoice_date) INCLUDE (customer_id, status);
GO
