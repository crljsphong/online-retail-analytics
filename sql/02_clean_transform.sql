-- Clean and classify the rows loaded by 01_build_cleaned_base.sql.
-- Run once on the freshly loaded table. This script deletes rows and adds columns.
-- Check the result with 03_validate_cleaned.sql.


-- 1. Remove exact duplicates across the eight transaction fields.
-- Exclude source_sheet because the worksheets overlap. Keep the first copy by source_sheet.

WITH dedup_rows_cte AS (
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
DELETE FROM dedup_rows_cte
WHERE dupe_rows > 1;


-- 2. Remove TEST-prefixed stock codes. Expect 17 test rows (TEST001 and TEST002).

DELETE FROM dbo.cleaned_online_retail
WHERE stock_code LIKE 'TEST%';


-- 3. Flag invoices starting with C as returns or cancellations. Expect 19,100 rows.

ALTER TABLE dbo.cleaned_online_retail
ADD is_return BIT NULL;

UPDATE dbo.cleaned_online_retail
SET is_return =
    CASE
        WHEN invoice LIKE 'C%' THEN 1
        ELSE 0
    END;


-- 4. Flag negative quantities on non-C invoices as stock adjustments. Expect 3,393 rows.

ALTER TABLE dbo.cleaned_online_retail
ADD is_stock_adjustment BIT NULL;

UPDATE dbo.cleaned_online_retail
SET is_stock_adjustment =
    CASE
        WHEN invoice NOT LIKE 'C%' AND quantity < 0 THEN 1
        ELSE 0
    END;


-- 5. Classify invoice lines by stock code. Leave unmatched codes NULL for review.

ALTER TABLE dbo.cleaned_online_retail
ADD line_item_type VARCHAR(20) NULL;

UPDATE dbo.cleaned_online_retail
SET line_item_type =
    CASE
        WHEN stock_code = 'D' THEN 'discount'
        WHEN stock_code = 'S' THEN 'sample'
        WHEN stock_code IN ('AMAZONFEE', 'BANK CHARGES', 'CRUK') THEN 'fee'
        WHEN stock_code LIKE 'C2%' OR stock_code LIKE 'C3%' OR stock_code LIKE 'DOT%' OR stock_code LIKE 'POST%' THEN 'shipping'
        WHEN stock_code IN ('B', 'M', 'GIFT') OR stock_code LIKE 'ADJUST%' THEN 'adjustment'
        WHEN stock_code LIKE 'gift[_]0%' THEN 'gift_voucher'
        WHEN stock_code LIKE 'DCGS%' OR stock_code LIKE 'PADS%' OR stock_code LIKE 'SP%' OR stock_code LIKE '[0-9]%' THEN 'product'
        ELSE NULL
    END;


-- 6. Fix the leading space in six Bank Charges descriptions after deduplication.
-- This lets duplicate detection use the original descriptions. Other descriptions stay as loaded.

UPDATE dbo.cleaned_online_retail
SET description = 'Bank Charges'
WHERE stock_code = 'BANK CHARGES'
	AND description = ' Bank Charges';
