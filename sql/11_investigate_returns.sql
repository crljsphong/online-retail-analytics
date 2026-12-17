-- ============================================================
-- 11_investigate_returns.sql
-- Purpose:
-- Preserve the bounded returns investigation: rank product amounts,
-- compare selected codes, and inspect possible reversal candidates.
--
-- Prerequisite: the accepted OnlineRetail star schema is populated.
-- Select the OnlineRetail database in SSMS before running.
-- Read-only: SELECT queries only; no build or data changes.
--
-- Provenance: SQLQuery7.sql through SQLQuery10.sql contain logic
-- recovered from the owner's earlier ChatGPT conversation, with
-- formatting normalized. Query logic and literal values are retained.
-- Recovered conversation logic is not proof of verified execution.
-- All four queries remain separate because their grains differ.
-- Static review only on 2026-11-03. SQL Server execution and
-- reconciliation of these saved versions are pending.
-- Historical documented results are comparison targets, not
-- evidence that these exact files have already produced them.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Ten products with the lowest signed return amounts
--
-- Source: recovered SQLQuery7.sql.
-- ORDER BY signed amount ascending ranks the most negative totals
-- first. This is not a ranking by return frequency or absolute value.
-- COUNT(*) counts return lines, not returned units or invoices.
-- TOP 10 has no tie-breaker in the source; equal amounts at the
-- boundary can change which rows appear. Preserve that limitation.
-- ------------------------------------------------------------

SELECT TOP 10
	i.stock_code,
	COUNT(*) AS return_line_count,
	SUM(f.line_amount) AS total_return_amount
FROM dbo.fact_invoice_line AS f
INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
WHERE
	i.line_item_type = 'product'
	AND f.is_stock_adjustment = 0
	AND f.is_return = 1
GROUP BY
	i.stock_code
ORDER BY
	total_return_amount;

-- ------------------------------------------------------------
-- 2. Compare sales and return activity for selected stock codes
--
-- Source: recovered SQLQuery8.sql.
-- Keep the original codes 22423, 85123A, and 71477 as investigation
-- evidence; they do not represent all products or a random sample.
-- GROUP BY stock_code and is_return separates line counts and
-- signed amounts. Missing groups are absent, not automatically zero.
-- The source has no ORDER BY, so row order is not guaranteed.
-- Comparison alone does not match a return to its original sale.
-- ------------------------------------------------------------

SELECT
	i.stock_code,
	f.is_return,
	COUNT(*) AS line_count,
	SUM(f.line_amount) AS total_amount
FROM dbo.fact_invoice_line AS f
INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
WHERE
	i.line_item_type = 'product'
	AND i.stock_code IN ('22423', '85123A', '71477')
	AND f.is_stock_adjustment = 0
GROUP BY
	i.stock_code,
	f.is_return;

-- ------------------------------------------------------------
-- 3. Inspect exceptional return documents for stock code 71477
--
-- Source: recovered SQLQuery9.sql.
-- Group by invoice AND invoice_datetime, preserving the source
-- investigation grain. One invoice with several timestamps could
-- therefore appear in several result rows.
-- SUM(quantity) and SUM(line_amount) stay signed. TOP 10 returns
-- the lowest signed amounts, with the original tie-order limitation.
-- Large negative values motivate inspection; they do not prove error
-- or establish an actual refund or reversal relationship.
-- ------------------------------------------------------------

SELECT TOP 10
	f.invoice,
	f.invoice_datetime,
	COUNT(*) AS return_line_count,
	SUM(f.quantity) AS return_quantity,
	SUM(f.line_amount) AS returned_amount
FROM dbo.fact_invoice_line AS f
INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
WHERE
	i.line_item_type = 'product'
	AND i.stock_code = '71477'
	AND f.is_stock_adjustment = 0
	AND f.is_return = 1
GROUP BY
	f.invoice,
	f.invoice_datetime
ORDER BY
	returned_amount;

-- ------------------------------------------------------------
-- 4. Inspect possible sales counterparts by positive quantities
--
-- Source: recovered SQLQuery10.sql.
-- Preserve the original quantities 1152, 420, 360, and 96 and
-- stock code 71477. Positive sales rows of these sizes are candidates
-- for manual comparison, not confirmed matches to the return rows.
-- The query does not match customer, price, original invoice, or
-- timing against a specific return. Do not automatically net these
-- rows out or label a reversal as proven. The query is read-only.
-- Equal timestamps have no source tie-breaker; row order may vary.
-- ------------------------------------------------------------

SELECT
	f.invoice,
	f.invoice_datetime,
	f.quantity,
	f.unit_price,
	f.line_amount
FROM dbo.fact_invoice_line AS f
INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
WHERE
	i.line_item_type = 'product'
	AND i.stock_code = '71477'
	AND f.quantity IN (1152, 420, 360, 96)
	AND f.is_stock_adjustment = 0
	AND f.is_return = 0
ORDER BY
	f.invoice_datetime;
