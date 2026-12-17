-- ============================================================
-- 01_build_cleaned_base.sql
-- Purpose:
-- Create the cleaned table structure and populate it from
-- dbo.staging_online_retail before any cleaning transformations
-- are applied.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Create cleaned base table
--
-- The base table initially contains the same nine core fields
-- as the staging table, but uses standardized snake_case names.
--
-- NULL is written explicitly to make the intended schema clear.
-- ------------------------------------------------------------

CREATE TABLE dbo.cleaned_online_retail (
    invoice VARCHAR(20) NULL,
    stock_code VARCHAR(20) NULL,
    description VARCHAR(255) NULL,
    quantity INT NULL,
    invoice_date DATETIME2(7) NULL,
    price DECIMAL(10,2) NULL,
    customer_id INT NULL,
    country VARCHAR(100) NULL,
    source_sheet VARCHAR(20) NULL
);


-- ------------------------------------------------------------
-- 2. Populate cleaned base table from staging
--
-- The staging columns are mapped explicitly to the standardized
-- cleaned-table column names.
--
-- No deduplication or other cleaning is applied at this stage.
-- Expected initial row count: 1,067,371
-- ------------------------------------------------------------

INSERT INTO dbo.cleaned_online_retail (
    invoice,
    stock_code,
    description,
    quantity,
    invoice_date,
    price,
    customer_id,
    country,
    source_sheet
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
    SourceSheet
FROM dbo.staging_online_retail;