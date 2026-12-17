-- ============================================================
-- 02_clean_transform.sql
-- Purpose:
-- Clean and enrich dbo.cleaned_online_retail after the base
-- table has been created and populated from staging.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Remove duplicate transaction rows
--
-- Duplicate definition:
-- Rows are considered duplicates when the eight business-data
-- columns are identical.
--
-- source_sheet is excluded from PARTITION BY because the same
-- transaction can appear across the two source worksheets.
--
-- ORDER BY source_sheet provides a consistent preference when
-- identical rows exist across source worksheets.
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- 2. Remove test transactions
--
-- TEST001 and TEST002 are non-business test records.
-- The validated rule removes all stock codes beginning with TEST.
-- Expected rows removed: 17
-- ------------------------------------------------------------

DELETE FROM dbo.cleaned_online_retail
WHERE stock_code LIKE 'TEST%';


-- ------------------------------------------------------------
-- 3. Add and populate return indicator
--
-- Return/cancellation transactions are identified by invoice
-- numbers beginning with C.
--
-- Validated return rows: 19,100
-- ------------------------------------------------------------

ALTER TABLE dbo.cleaned_online_retail
ADD is_return BIT NULL;

UPDATE dbo.cleaned_online_retail
SET is_return =
    CASE
        WHEN invoice LIKE 'C%' THEN 1
        ELSE 0
    END;


-- ------------------------------------------------------------
-- 4. Add and populate stock-adjustment indicator
--
-- Negative-quantity rows that are not cancellation invoices
-- are treated as stock adjustments.
--
-- Validated stock-adjustment rows: 3,393
-- ------------------------------------------------------------

ALTER TABLE dbo.cleaned_online_retail
ADD is_stock_adjustment BIT NULL;

UPDATE dbo.cleaned_online_retail
SET is_stock_adjustment =
    CASE
        WHEN invoice NOT LIKE 'C%' AND quantity < 0 THEN 1
        ELSE 0
    END;


-- ------------------------------------------------------------
-- 5. Add and populate line-item classification
--
-- Every cleaned invoice line is classified into one of:
-- product, shipping, adjustment, discount, fee, sample,
-- or gift_voucher.
--
-- ELSE NULL is retained intentionally so unexpected stock codes
-- remain visible during validation rather than being incorrectly
-- classified as products.
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- 6. Correct the known Bank Charges leading space
--
-- The accepted dataset contained six rows with this description.
-- Apply the correction after deduplication so the original
-- duplicate rule still compares the source descriptions.
-- Other descriptions, including NULLs, are left unchanged.
-- ------------------------------------------------------------

UPDATE dbo.cleaned_online_retail
SET description = 'Bank Charges'
WHERE stock_code = 'BANK CHARGES'
	AND description = ' Bank Charges';
