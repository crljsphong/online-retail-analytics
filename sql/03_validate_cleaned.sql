-- Read-only checks for the cleaned table after 02_clean_transform.sql.


-- ------------------------------------------------------------
-- 1. Validate final cleaned row count
--
-- Expected result: 1,033,019
-- ------------------------------------------------------------

SELECT COUNT(*) AS cleaned_row_count
FROM dbo.cleaned_online_retail;


-- 2. Check for duplicate rows across the eight transaction fields, ignoring source_sheet.
-- Expect zero duplicate copies.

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


-- 3. Check that no TEST-prefixed rows remain.

SELECT COUNT(*) AS test_row_count
FROM dbo.cleaned_online_retail
WHERE stock_code LIKE 'TEST%';


-- 4. Check the C-prefix return flag. Expect 19,100 flagged C rows and zero mismatches.

SELECT COUNT(*) AS return_row_count
FROM dbo.cleaned_online_retail
WHERE is_return = 1
    AND invoice LIKE 'C%';


-- C-prefixed invoices with the flag set to 0.

SELECT COUNT(*) AS missed_return_count
FROM dbo.cleaned_online_retail
WHERE is_return = 0
    AND invoice LIKE 'C%';


-- Non-C invoices with the flag set to 1.

SELECT COUNT(*) AS incorrect_return_count
FROM dbo.cleaned_online_retail
WHERE is_return = 1
    AND invoice NOT LIKE 'C%';


-- 5. Check the stock-adjustment flag. Expect 3,393 flagged rows and zero mismatches.

SELECT COUNT(*) AS stock_adjustment_row_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 1;


-- Flagged rows that do not meet the rule.

SELECT COUNT(*) AS incorrect_stock_adjustment_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 1
    AND (
        quantity >= 0
        OR invoice LIKE 'C%'
    );


-- Unflagged rows with negative quantity on a non-C invoice.

SELECT COUNT(*) AS missed_stock_adjustment_count
FROM dbo.cleaned_online_retail
WHERE is_stock_adjustment = 0
    AND quantity < 0
    AND invoice NOT LIKE 'C%';


-- 6. Check for rows flagged as both returns and stock adjustments. Expect zero.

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


-- Expect zero unclassified rows.

SELECT COUNT(*) AS unclassified_row_count
FROM dbo.cleaned_online_retail
WHERE line_item_type IS NULL;


-- 8. Check the NULL values kept during cleaning.
-- Expect 4,274 missing descriptions and 235,150 missing customer IDs.

SELECT COUNT(*) AS null_description_count
FROM dbo.cleaned_online_retail
WHERE description IS NULL;


SELECT COUNT(*) AS null_customer_id_count
FROM dbo.cleaned_online_retail
WHERE customer_id IS NULL;


-- 9. Reconcile staging to cleaned.
-- Expect 1,067,371 staged rows minus 34,335 duplicate copies and 17 test rows,
-- leaving 1,033,019 cleaned rows.

SELECT COUNT(*) AS staging_row_count
FROM dbo.staging_online_retail;


SELECT COUNT(*) AS cleaned_row_count
FROM dbo.cleaned_online_retail;