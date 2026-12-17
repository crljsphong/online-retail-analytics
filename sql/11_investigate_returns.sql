-- Compare signed return amounts and inspect possible sales counterparts.
-- Run against the populated star schema in the OnlineRetail database.


-- 1. Rank ten products by most negative signed return amount.
-- The count measures flagged lines. Ties at the cutoff can change which products appear.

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

-- 2. Compare signed amounts and line counts for the selected stock codes by return flag.
-- A missing product/flag group is omitted. These totals do not link returns to sales.
-- Row order is unspecified.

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

-- 3. Inspect the most negative return totals for stock code 71477.
-- Group by invoice and timestamp, so an invoice can appear more than once.
-- Quantities and amounts stay signed. Ties at the cutoff can change which rows appear.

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

-- 4. Find sales lines for 71477 with quantities that may correspond to flagged lines.
-- Use quantity to shortlist candidates. Check customer, price, timing, and invoice details before calling a match.
-- Keep these candidates in the baseline. Rows with the same timestamp can appear in any order.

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
