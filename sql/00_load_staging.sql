-- Load the two worksheet exports for 01_build_cleaned_base.sql.
-- Their date ranges overlap. SourceSheet keeps track of each row's worksheet.
--
-- Use a fresh disposable database in SSMS. Confirm both tables are absent.
-- Use SQL Server 2017+ on Windows and a VARCHAR collation that can store the pound sign.
-- Check dateformat mdy with DBCC USEROPTIONS before importing.
-- Replace both <CSV_FOLDER> placeholders with an absolute folder SQL Server can read.
-- Use UTF-8 CSVs with headers and the eight fields in table-column order.
-- Table management and bulk load permissions are required.
-- The CSV's Customer ID field loads into CustomerID by position.
--
-- Run one statement at a time and check each result before continuing.
-- Stop on an error or an unexpected result. Check which steps already ran before retrying.
-- The combined script, including the final DROP, has only had a static review.


-- ------------------------------------------------------------
-- 1. Create the intermediate and staging tables
-- ------------------------------------------------------------

CREATE TABLE dbo.intermediate_online_retail (
    Invoice VARCHAR(20) NULL,
    StockCode VARCHAR(20) NULL,
    Description VARCHAR(255) NULL,
    Quantity INT NULL,
    InvoiceDate DATETIME2(7) NULL,
    Price DECIMAL(10,2) NULL,
    CustomerID INT NULL,
    Country VARCHAR(100) NULL
);

CREATE TABLE dbo.staging_online_retail (
    Invoice VARCHAR(20) NULL,
    StockCode VARCHAR(20) NULL,
    Description VARCHAR(255) NULL,
    Quantity INT NULL,
    InvoiceDate DATETIME2(7) NULL,
    Price DECIMAL(10,2) NULL,
    CustomerID INT NULL,
    Country VARCHAR(100) NULL,
    SourceSheet VARCHAR(20) NULL
);


-- ------------------------------------------------------------
-- 2. Load the 2009-2010 worksheet
-- ------------------------------------------------------------

BULK INSERT dbo.intermediate_online_retail
FROM '<CSV_FOLDER>\2009_2010.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    CODEPAGE = '65001'
);

-- Manual check before transfer: 525,461 rows, 2009-12-01 07:45 through 2010-12-09 20:01.
SELECT
    COUNT(*) AS row_count,
    MIN(InvoiceDate) AS first_invoice_date,
    MAX(InvoiceDate) AS last_invoice_date
FROM dbo.intermediate_online_retail;

INSERT INTO dbo.staging_online_retail (
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    CustomerID,
    Country,
    SourceSheet
)
SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    CustomerID,
    Country,
    'Year 2009-2010'
FROM dbo.intermediate_online_retail;

-- Manual check: confirm 525,461 staged rows before clearing intermediate.
SELECT COUNT(*) AS row_count
FROM dbo.staging_online_retail;

TRUNCATE TABLE dbo.intermediate_online_retail;


-- ------------------------------------------------------------
-- 3. Load the 2010-2011 worksheet
-- ------------------------------------------------------------

BULK INSERT dbo.intermediate_online_retail
FROM '<CSV_FOLDER>\2010_2011.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    CODEPAGE = '65001'
);

-- Manual check before transfer: 541,910 rows, 2010-12-01 08:26 through 2011-12-09 12:50.
SELECT
    COUNT(*) AS row_count,
    MIN(InvoiceDate) AS first_invoice_date,
    MAX(InvoiceDate) AS last_invoice_date
FROM dbo.intermediate_online_retail;

INSERT INTO dbo.staging_online_retail (
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    CustomerID,
    Country,
    SourceSheet
)
SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    CustomerID,
    Country,
    'Year 2010-2011'
FROM dbo.intermediate_online_retail;


-- ------------------------------------------------------------
-- 4. Manually validate staging
-- ------------------------------------------------------------

-- Expect only Year 2009-2010 (525,461) and Year 2010-2011 (541,910).
-- Together these account for all 1,067,371 rows.
SELECT
    SourceSheet,
    COUNT(*) AS row_count
FROM dbo.staging_online_retail
GROUP BY SourceSheet;

-- Expect zero descriptions containing the known corrupted sequence.
SELECT COUNT(*) AS corrupted_descriptions
FROM dbo.staging_online_retail
WHERE Description LIKE '%-ú%';


-- ------------------------------------------------------------
-- 5. Run cleanup separately after confirming the results
-- ------------------------------------------------------------

DROP TABLE dbo.intermediate_online_retail;
