-- ============================================================
-- 03_validate_cleaned.sql
-- Purpose:
-- Validate that dbo.cleaned_online_retail was reconstructed
-- correctly after running the build and transformation scripts.
--
-- This script does not modify data.
-- It only performs validation checks.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Validate final cleaned row count
--
-- Expected result: 1,033,019
-- ------------------------------------------------------------

SELECT COUNT(*) AS cleaned_row_count
FROM dbo.cleaned_online_retail;


-- ------------------------------------------------------------
-- 2. Validate that duplicate transaction rows were removed
--
-- Duplicate identity is based on the eight business-data
-- columns. source_sheet is excluded because identical business
-- rows may have originated from different source worksheets.
--
-- Expected duplicate_row_count: 0
-- ------------------------------------------------------------

WITH dupe_rows_cte AS (
    SELECT
        invoice,
        stock_code,
        description,
        quantity,
        invoice_date,
        price,
        customer_id,
        country,
        ROW_NUMBER() OVER (
            PARTITION BY
                invoice,
                stock_code,
                description,
                quantity,
                invoice_date,
                price,
                customer_id,
                country
            ORDER BY source_sheet
        ) AS dupe_rows
    FROM dbo.cleaned_online_retail
)
SELECT COUNT(*) AS duplicate_row_count
FROM dupe_rows_cte
WHERE dupe_rows > 1;


-- ------------------------------------------------------------
-- 3. Validate removal of test records
--
-- TEST001 and TEST002 were identified as non-business
-- test records.
--
-- Expected test_row_count: 0
-- ------------------------------------------------------------

SELECT COUNT(*) AS test_row_count
FROM dbo.cleaned_online_retail
WHERE stock_code LIKE 'TEST%';


-- ------------------------------------------------------------
-- 4. Validate is_return
--
-- Accepted rule:
-- Invoice numbers beginning with C are returns/cancellations.
--
-- Expected return_row_count: 19,100
-- Expected mismatch counts: 0
-- ------------------------------------------------------------

SELECT COUNT(*) AS return_row_count
FROM dbo.cleaned_online_retail
WHERE is_return = 1
    AND invoice LIKE 'C%';


-- Return flag should never be 0 when invoice starts with C.

SELECT COUNT(*) AS missed_return_count
FROM dbo.cleaned_online_retail
WHERE is_return = 0
    AND invoice LIKE 'C%';


-- Return flag should never be 1 when invoice does not start with C.

SELECT COUNT(*) AS incorrect_return_count
FROM dbo.cleaned_online_retail
WHERE is_return = 1
    AND invoice NOT LIKE 'C%';


-- ------------------------------------------------------------
-- 5. Validate is_stock_adjustment
--
-- Accepted rule:
-- Negative quantity on a non-C invoice is treated as a
-- stock adjustment.
--
-- Expected stock_adjustment_row_count: 3,393
-- Expected mismatch counts: 0
-- ------------------------------------------------------------

SELECT COUNT(*) AS stock_adjustment_row_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 1;


-- Flagged stock adjustments should never have a non-negative
-- quantity or a C-prefixed invoice.

SELECT COUNT(*) AS incorrect_stock_adjustment_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 1
    AND (
        quantity >= 0
        OR invoice LIKE 'C%'
    );


-- Rows meeting the stock-adjustment rule should never be
-- left unflagged.

SELECT COUNT(*) AS missed_stock_adjustment_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 0
    AND quantity < 0
    AND invoice NOT LIKE 'C%';


-- ------------------------------------------------------------
-- 6. Validate return / stock-adjustment overlap
--
-- A row should not simultaneously be classified as both
-- a return and a stock adjustment.
--
-- Expected overlap_row_count: 0
-- ------------------------------------------------------------

SELECT COUNT(*) AS overlap_row_count
FROM dbo.cleaned_online_retail
WHERE is_return = 1
    AND is_stock_adjustment = 1;


-- ------------------------------------------------------------
-- 7. Validate line-item classifications
--
-- Expected counts:
--
-- product         = 1,027,235
-- shipping        =     3,789
-- adjustment      =     1,469
-- discount        =       173
-- fee             =       152
-- sample          =       101
-- gift_voucher    =       100
--
-- Total           = 1,033,019
-- ------------------------------------------------------------

SELECT
    line_item_type,
    COUNT(*) AS row_count
FROM dbo.cleaned_online_retail
GROUP BY line_item_type
ORDER BY line_item_type;


-- No rows should remain unclassified.
--
-- Expected unclassified_row_count: 0

SELECT COUNT(*) AS unclassified_row_count
FROM dbo.cleaned_online_retail
WHERE line_item_type IS NULL;


-- ------------------------------------------------------------
-- 8. Validate intentionally retained NULL values
--
-- These NULL values were investigated and intentionally retained
-- rather than removed or imputed.
--
-- Expected:
-- NULL description = 4,274
-- NULL customer_id = 235,150
-- ------------------------------------------------------------

SELECT COUNT(*) AS null_description_count
FROM dbo.cleaned_online_retail
WHERE description IS NULL;


SELECT COUNT(*) AS null_customer_id_count
FROM dbo.cleaned_online_retail
WHERE customer_id IS NULL;


-- ------------------------------------------------------------
-- 9. Validate staging-to-cleaned row reconciliation
--
-- Expected:
--
-- staging rows              = 1,067,371
-- duplicate rows removed    =    34,335
-- test rows removed         =        17
-- total rows removed        =    34,352
-- cleaned rows              = 1,033,019
-- ------------------------------------------------------------

SELECT COUNT(*) AS staging_row_count
FROM dbo.staging_online_retail;


SELECT COUNT(*) AS cleaned_row_count
FROM dbo.cleaned_online_retail;