-- ============================================================
-- 06_build_fact.sql
-- Purpose:
-- Record how we created, loaded, checked, and linked the
-- invoice-line fact table in SQL Server Management Studio (SSMS).
--
-- Prerequisites: Phase 1 cleaned table and all four dimensions
-- from 05_build_dimensions.sql already exist and are populated.
-- Run CREATE and INSERT only for a fresh fact-table build. Do not
-- rerun them against the existing populated fact table.
--
-- Provenance: The CREATE TABLE statement below was preserved in
-- the earlier project consolidation request. The INSERT below
-- follows the restored SQLQuery4.sql, with formatting adjusted
-- for this journal. No SQL was executed during this update.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Create the fact table
--
-- Grain: one recorded invoice line per row.
-- invoice_line_key is a warehouse row identifier. IDENTITY makes
-- SQL Server generate its number; PRIMARY KEY makes it unique.
-- The four dimension-key columns will become FOREIGN KEYs after
-- we load and check the rows. A JOIN used to load a key does not
-- itself enforce a permanent relationship.
-- ------------------------------------------------------------

CREATE TABLE dbo.fact_invoice_line (
    invoice_line_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    date_key INT NOT NULL,
    customer_key INT NOT NULL,
    item_key INT NOT NULL,
    country_key INT NOT NULL,
    invoice VARCHAR(20) NOT NULL,
    invoice_datetime DATETIME2(7) NOT NULL,
    description VARCHAR(255) NULL,
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    is_return BIT NOT NULL,
    is_stock_adjustment BIT NOT NULL,
    line_amount DECIMAL(21,2) NOT NULL
);


-- ------------------------------------------------------------
-- 2. Load one fact row for each cleaned invoice line
--
-- Four LEFT JOINs look up the surrogate keys already stored in
-- dimensions while keeping the source rows visible during mapping.
-- CAST removes the time of day so invoice_date matches full_date.
-- The customer JOIN uses plain equality on non-NULL IDs.
--
-- Our first customer JOIN included an OR condition to match NULL
-- source IDs to Unknown Customer. It ran very slowly. We removed
-- that OR and used CASE below to assign key -1 when the source
-- customer_id is NULL. The source customer_id itself stays NULL.
--
-- The expression quantity * price is stored as signed
-- line_amount. It is not automatically a revenue definition.
-- The INSERT below preserves the joins, CASE mapping, and selected
-- columns from the restored SQLQuery4.sql.
-- ------------------------------------------------------------

INSERT INTO dbo.fact_invoice_line (
    date_key, customer_key, item_key, country_key,
    invoice, invoice_datetime, description, quantity,
    unit_price, is_return, is_stock_adjustment, line_amount
)
SELECT
    ddate.date_key,
    CASE
        WHEN c.customer_id IS NULL THEN -1
        ELSE dcustomer.customer_key
    END AS customer_key,
    ditem.item_key,
    dcountry.country_key,
    c.invoice,
    c.invoice_date AS invoice_datetime,
    c.description,
    c.quantity,
    c.price AS unit_price,
    c.is_return,
    c.is_stock_adjustment,
    c.quantity * c.price AS line_amount
FROM dbo.cleaned_online_retail AS c
LEFT JOIN dbo.dim_date AS ddate
    ON CAST(c.invoice_date AS DATE) = ddate.full_date
LEFT JOIN dbo.dim_customer AS dcustomer
    ON c.customer_id = dcustomer.customer_id
LEFT JOIN dbo.dim_item AS ditem
    ON c.stock_code = ditem.stock_code
LEFT JOIN dbo.dim_country AS dcountry
    ON c.country = dcountry.country_name;


-- ------------------------------------------------------------
-- 3. Check the loaded rows before adding foreign keys
--
-- Recorded result: source and fact each had 1,033,019 rows.
-- The checks below are readable equivalents of the documented
-- validation; exact original query text is unavailable.
-- ------------------------------------------------------------

SELECT COUNT(*) AS cleaned_source_rows
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS fact_rows
FROM dbo.fact_invoice_line;

-- Recorded result: zero NULLs in all four fact key columns.

SELECT COUNT(*) AS rows_with_null_dimension_key
FROM dbo.fact_invoice_line
WHERE date_key IS NULL
   OR customer_key IS NULL
   OR item_key IS NULL
   OR country_key IS NULL;

-- Each LEFT JOIN finds a fact key with no matching dimension row.
-- Recorded result: zero unmatched rows for each relationship.

SELECT COUNT(*) AS unmatched_date_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_date AS d ON d.date_key = f.date_key
WHERE d.date_key IS NULL;

SELECT COUNT(*) AS unmatched_customer_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_customer AS d ON d.customer_key = f.customer_key
WHERE d.customer_key IS NULL;

SELECT COUNT(*) AS unmatched_item_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_item AS d ON d.item_key = f.item_key
WHERE d.item_key IS NULL;

SELECT COUNT(*) AS unmatched_country_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_country AS d ON d.country_key = f.country_key
WHERE d.country_key IS NULL;

-- Recorded result: 235,150 fact rows use Unknown Customer.

SELECT COUNT(*) AS unknown_customer_fact_rows
FROM dbo.fact_invoice_line
WHERE customer_key = -1;


-- ------------------------------------------------------------
-- 4. Add the four FOREIGN KEY constraints, one at a time
--
-- These names and relationships are recorded in the project
-- task. ALTER TABLE creates an enforced relationship after the
-- existing fact rows have been checked.
-- ------------------------------------------------------------

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_date
FOREIGN KEY (date_key) REFERENCES dbo.dim_date (date_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_customer
FOREIGN KEY (customer_key) REFERENCES dbo.dim_customer (customer_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_item
FOREIGN KEY (item_key) REFERENCES dbo.dim_item (item_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_country
FOREIGN KEY (country_key) REFERENCES dbo.dim_country (country_key);

-- 07_validate_star_schema.sql records the full checks performed
-- after the constraints were added.
