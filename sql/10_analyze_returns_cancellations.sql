-- Measure returns and cancellations by product line, signed value, and invoice document.
-- Run against the populated star schema in the OnlineRetail database.


-- 1. Count eligible product lines and sum signed amounts by return flag.
-- The C invoice prefix provides the flag. It cannot confirm physical returns, refunds, or original invoices.
-- Exclude stock adjustments and non-product lines. The cleaned-table total of 19,100 flagged rows
-- covers all line types.

WITH return_summary AS (
	SELECT
		f.is_return,
		COUNT(*) AS line_count,
		SUM(f.line_amount) AS total_amount
	FROM dbo.fact_invoice_line AS f
	INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_stock_adjustment = 0
	GROUP BY f.is_return
)

SELECT
	is_return,
	line_count,
	total_amount
FROM return_summary
ORDER BY is_return;

-- 2. Divide flagged lines by all eligible product lines for the line share.
-- For the value ratio, sum the signed flagged amounts first, then take the absolute value.
-- Divide by the signed non-return product amount. Offsetting flagged amounts reduce the net numerator.
-- Zero denominators or an empty eligible population yield NULL.

WITH return_summary AS (
	SELECT
		f.is_return,
		COUNT(*) AS line_count,
		SUM(f.line_amount) AS total_amount
	FROM dbo.fact_invoice_line AS f
	INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_stock_adjustment = 0
	GROUP BY f.is_return
)

SELECT
	100.00 * SUM(CASE
		WHEN is_return = 1 THEN line_count ELSE 0
		END) / NULLIF(SUM(line_count), 0) AS return_line_pct,
	100.00 * ABS(SUM(CASE
		WHEN is_return = 1 THEN total_amount ELSE 0
		END)) / NULLIF(SUM(CASE
		WHEN is_return = 0 THEN total_amount
		ELSE 0
	END), 0) AS return_value_pct
FROM return_summary;

-- 3. Count distinct invoice documents within each flag group.
-- The invoice prefix makes the groups disjoint, so their counts add to all qualifying documents.
-- This share measures flagged documents. It cannot estimate how often an original order was returned.

WITH invoice_summary AS (
	SELECT
		f.is_return,
		COUNT(DISTINCT f.invoice) AS distinct_invoice_count
	FROM dbo.fact_invoice_line AS f
	INNER JOIN dbo.dim_item AS i
	ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_stock_adjustment = 0
	GROUP BY
		f.is_return
)
SELECT
	is_return,
	distinct_invoice_count,
	100.0 * distinct_invoice_count /
		NULLIF(SUM(distinct_invoice_count) OVER (), 0) AS invoice_document_share_pct
FROM invoice_summary
ORDER BY is_return;
