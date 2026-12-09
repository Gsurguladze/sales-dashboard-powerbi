-- A read-only login for Power BI: it can read the rpt views and nothing else.
-- The password comes from the READER_PASSWORD environment variable (sqlcmd
-- reads environment variables as scripting variables); it is never stored here.
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'report_reader')
    CREATE LOGIN report_reader WITH PASSWORD = N'$(READER_PASSWORD)', DEFAULT_DATABASE = SalesDemo, CHECK_POLICY = ON;
ELSE
    ALTER LOGIN report_reader WITH PASSWORD = N'$(READER_PASSWORD)';
GO
USE SalesDemo;
GO
IF USER_ID(N'report_reader') IS NULL
    CREATE USER report_reader FOR LOGIN report_reader;
GRANT SELECT ON SCHEMA::rpt TO report_reader;
GO
