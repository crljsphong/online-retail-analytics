-- Read-only checks for the populated star schema. Run after adding the foreign keys.


-- A. Check row counts.
-- Expect 739 dates (2009-12-01 through 2011-12-09), 5,941 customers,
-- 5,129 items, and 43 countries.

SELECT COUNT(*) AS date_rows, MIN(full_date) AS first_date,
       MAX(full_date) AS last_date
FROM dbo.dim_date;

SELECT COUNT(*) AS customer_rows
FROM dbo.dim_customer;

SELECT COUNT(*) AS item_rows
FROM dbo.dim_item;

SELECT COUNT(*) AS country_rows
FROM dbo.dim_country;

-- Expect 1,033,019 rows in both the cleaned source and the fact table.
-- Matching counts can still hide differences between individual rows.

SELECT COUNT(*) AS cleaned_source_rows
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS fact_rows
FROM dbo.fact_invoice_line;


-- B. Check NULL keys, dimension uniqueness, and Unknown Customer.
-- Expect zero NULL fact keys.

SELECT COUNT(*) AS rows_with_null_dimension_key
FROM dbo.fact_invoice_line
WHERE date_key IS NULL
   OR customer_key IS NULL
   OR item_key IS NULL
   OR country_key IS NULL;

-- Expect no duplicate groups in any dimension.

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

-- Expect one Unknown Customer row with key -1 and a NULL source ID.

SELECT customer_key, customer_id
FROM dbo.dim_customer
WHERE customer_key = -1;

SELECT COUNT(*) AS unknown_customer_member_count
FROM dbo.dim_customer
WHERE customer_key = -1 AND customer_id IS NULL;

-- Expect 235,150 missing source IDs and the same number of fact rows mapped to -1.

SELECT COUNT(*) AS source_null_customer_rows
FROM dbo.cleaned_online_retail
WHERE customer_id IS NULL;

SELECT COUNT(*) AS fact_unknown_customer_rows
FROM dbo.fact_invoice_line
WHERE customer_key = -1;


-- C. Check for fact keys with no match in their dimension. Expect zero for each relationship.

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


-- D. Compare the source and fact totals column by column.
-- Expect 1,033,019 rows, signed quantity of 10,409,722, and signed line amount of GBP 18,855,330.18.
-- Expect 19,100 return rows, 3,393 stock adjustments, 235,150 missing or unknown customer rows,
-- and 4,274 NULL descriptions.
-- Convert each source line amount to the fact column's DECIMAL(21,2) before summing.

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

-- Expect zero fact rows where line_amount differs from quantity * unit_price.

SELECT COUNT(*) AS incorrect_line_amount_rows
FROM dbo.fact_invoice_line
WHERE line_amount <> CONVERT(DECIMAL(21,2), quantity * unit_price);


-- E. Check key metadata for the fact and four dimensions.
-- Expect all four fact foreign keys enabled (is_disabled = 0) and trusted (is_not_trusted = 0).
-- In sys.key_constraints, type = 'PK' identifies a primary key. Check all five tables by table ID,
-- since SQL Server can generate different constraint names.

SELECT *
FROM sys.foreign_keys;

SELECT *
FROM sys.key_constraints;

-- These queries list database-wide constraints. Check the results for the five star-schema tables.
