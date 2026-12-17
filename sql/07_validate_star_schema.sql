-- ============================================================
-- 07_validate_star_schema.sql
-- Purpose:
-- Record the simple checks used to review the Phase 2 star schema.
-- Run after the four dimensions, fact table, and foreign keys exist.
-- This file contains SELECT queries only; it does not change data.
--
-- Provenance: Results in comments were recorded from the owner's
-- earlier SQL Server work, not from this journal rewrite. The exact
-- original text of every validation query is unavailable, so these
-- are readable equivalents of the documented checks. Running this
-- file now will produce new results that should be compared with
-- those historical values.
-- ============================================================


-- ------------------------------------------------------------
-- A. Row counts
--
-- Recorded dimension results: 739 dates, 5,941 customers,
-- 5,129 items, and 43 countries. The date range was
-- 2009-12-01 through 2011-12-09.
-- ------------------------------------------------------------

SELECT COUNT(*) AS date_rows, MIN(full_date) AS first_date,
       MAX(full_date) AS last_date
FROM dbo.dim_date;

SELECT COUNT(*) AS customer_rows
FROM dbo.dim_customer;

SELECT COUNT(*) AS item_rows
FROM dbo.dim_item;

SELECT COUNT(*) AS country_rows
FROM dbo.dim_country;

-- Recorded result: 1,033,019 rows in both the cleaned source
-- and fact table. This checks row counts, not row-by-row identity.

SELECT COUNT(*) AS cleaned_source_rows
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS fact_rows
FROM dbo.fact_invoice_line;


-- ------------------------------------------------------------
-- B. NULL values, dimension uniqueness, and Unknown Customer
--
-- COUNT(*) counts rows, including rows with NULL values. A
-- WHERE ... IS NULL condition finds the missing values directly.
-- Recorded result: no NULL fact foreign keys.
-- ------------------------------------------------------------

SELECT COUNT(*) AS rows_with_null_dimension_key
FROM dbo.fact_invoice_line
WHERE date_key IS NULL
   OR customer_key IS NULL
   OR item_key IS NULL
   OR country_key IS NULL;

-- A duplicate query returns a row only if the same member occurs
-- more than once. Recorded result: no duplicate groups in any
-- of the four dimensions.

SELECT full_date, COUNT(*) AS duplicate_count
FROM dbo.dim_date
GROUP BY full_date
HAVING COUNT(*) > 1;

SELECT customer_id, COUNT(*) AS duplicate_count
FROM dbo.dim_customer
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1;

SELECT stock_code, COUNT(*) AS duplicate_count
FROM dbo.dim_item
GROUP BY stock_code
HAVING COUNT(*) > 1;

SELECT country_name, COUNT(*) AS duplicate_count
FROM dbo.dim_country
GROUP BY country_name
HAVING COUNT(*) > 1;

-- The single Unknown Customer member has customer_key = -1 and
-- customer_id = NULL. Recorded result: one such dimension row.

SELECT customer_key, customer_id
FROM dbo.dim_customer
WHERE customer_key = -1;

SELECT COUNT(*) AS unknown_customer_member_count
FROM dbo.dim_customer
WHERE customer_key = -1 AND customer_id IS NULL;

-- Recorded result: 235,150 source rows had no customer_id and
-- 235,150 fact rows mapped to customer_key = -1.

SELECT COUNT(*) AS source_null_customer_rows
FROM dbo.cleaned_online_retail
WHERE customer_id IS NULL;

SELECT COUNT(*) AS fact_unknown_customer_rows
FROM dbo.fact_invoice_line
WHERE customer_key = -1;


-- ------------------------------------------------------------
-- C. Check each foreign key relationship with a LEFT JOIN
--
-- A missing dimension match leaves dimension.key NULL.
-- Recorded result: zero unmatched fact rows for each key.
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- D. Compare measures with the cleaned source
--
-- Run the next two summaries and compare each matching column.
-- Historical values matched between source and fact:
-- rows                 1,033,019
-- signed quantity     10,409,722
-- signed line amount  18,855,330.18
-- return rows             19,100
-- stock-adjustment rows    3,393
-- missing/unknown customer rows 235,150
-- NULL descriptions        4,274
--
-- CONVERT to DECIMAL(21,2) keeps line arithmetic aligned with
-- the stored fact column. SUM of DECIMAL remains exact decimal
-- arithmetic. Signed line amount is not automatically revenue.
-- ------------------------------------------------------------

SELECT
    COUNT(*) AS source_rows,
    SUM(quantity) AS signed_quantity,
    SUM(CONVERT(DECIMAL(21,2), quantity * price)) AS signed_line_amount,
    SUM(CASE WHEN is_return = 1 THEN 1 ELSE 0 END) AS return_rows,
    SUM(CASE WHEN is_stock_adjustment = 1 THEN 1 ELSE 0 END) AS stock_adjustment_rows,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS missing_customer_rows,
    SUM(CASE WHEN description IS NULL THEN 1 ELSE 0 END) AS null_description_rows
FROM dbo.cleaned_online_retail;

SELECT
    COUNT(*) AS fact_rows,
    SUM(quantity) AS signed_quantity,
    SUM(line_amount) AS signed_line_amount,
    SUM(CASE WHEN is_return = 1 THEN 1 ELSE 0 END) AS return_rows,
    SUM(CASE WHEN is_stock_adjustment = 1 THEN 1 ELSE 0 END) AS stock_adjustment_rows,
    SUM(CASE WHEN customer_key = -1 THEN 1 ELSE 0 END) AS unknown_customer_rows,
    SUM(CASE WHEN description IS NULL THEN 1 ELSE 0 END) AS null_description_rows
FROM dbo.fact_invoice_line;

-- Recorded result: zero stored line amounts differed from
-- quantity * unit_price.

SELECT COUNT(*) AS incorrect_line_amount_rows
FROM dbo.fact_invoice_line
WHERE line_amount <> CONVERT(DECIMAL(21,2), quantity * unit_price);


-- ------------------------------------------------------------
-- E. Inspect the primary and foreign key metadata
--
-- These are the simple catalog queries used during the project.
-- In sys.foreign_keys, is_disabled = 0 means enabled and
-- is_not_trusted = 0 means trusted. The four named fact FKs
-- passed both checks in the recorded SQL Server results.
--
-- In sys.key_constraints, type = 'PK' identifies a primary key.
-- The recorded results showed is_enforced = 1 for all five PKs.
-- Check the table each PK belongs to; SQL Server generated the
-- original PK names automatically, so exact names can differ.
-- ------------------------------------------------------------

SELECT *
FROM sys.foreign_keys;

SELECT *
FROM sys.key_constraints;

-- This journal records the prior checks. A later run of these
-- SELECTs is a new verification and should be reviewed separately.
