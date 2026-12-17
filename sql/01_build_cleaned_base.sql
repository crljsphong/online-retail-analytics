-- Copy staging into the cleaned table with snake_case column names.
-- Run 00_load_staging.sql first. Create and load this table on a fresh build.
-- Run 02_clean_transform.sql after confirming the starting row count.


-- 1. Create the cleaned table with the nine staging fields.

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


-- 2. Copy all staging rows before cleaning. Expect 1,067,371 rows.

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