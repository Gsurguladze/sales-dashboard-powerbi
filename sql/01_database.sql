-- Creates the demo database and its three schemas.
--   erp  = source tables, shaped like a small ERP's sales module
--   rpt  = reporting views (star schema) that Power BI reads
--   util = helpers used only by the seed script
IF DB_ID(N'SalesDemo') IS NULL
    CREATE DATABASE SalesDemo;
GO
USE SalesDemo;
GO
IF SCHEMA_ID(N'erp') IS NULL EXEC (N'CREATE SCHEMA erp');
IF SCHEMA_ID(N'rpt') IS NULL EXEC (N'CREATE SCHEMA rpt');
IF SCHEMA_ID(N'util') IS NULL EXEC (N'CREATE SCHEMA util');
GO
