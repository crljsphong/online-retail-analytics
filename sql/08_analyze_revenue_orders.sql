-- ============================================================
-- 08_analyze_revenue_orders.sql
-- Purpose:
-- Review monthly net merchandise revenue and qualifying sales
-- orders, then compare January-November 2010 with 2011.
--
-- Prerequisite: the accepted OnlineRetail star schema is populated.
-- Select the OnlineRetail database in SSMS before running.
-- Read-only: SELECT queries only; no build or data changes.
--
-- Provenance: SQLQuery4.sql and SQLQuery5.sql were reconstructed,
-- not verified copies of the original executed SQL. The annual
-- percentage-change expressions are new reconstruction in this
-- organization pass; the source annual totals and filters remain.
-- Static review only on 2026-11-03. SQL Server execution and
-- reconciliation of these saved versions are pending.
-- Historical documented results are comparison targets, not
-- evidence that these exact files have already produced them.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Monthly revenue and qualifying sales orders
--
-- Source: reconstructed SQLQuery4.sql; query logic preserved.
-- Keep signed return/cancellation amounts in revenue. Restrict
-- only the invoice COUNT to non-return rows, so a sales-only WHERE
-- filter does not accidentally remove returns from the amount.
-- COUNT(DISTINCT ...) counts invoices rather than invoice lines.
-- Non-product types are outside merchandise revenue; all customer
-- identification states remain included. Stock adjustments are excluded.
-- GROUP BY year and month avoids mixing the same month across years.
-- The 25-month series includes partial December 2011; do not treat
-- that month as comparable to a complete December.
-- Historical owner-reported targets: monthly SQL/Excel matches;
-- full-period revenue 18,927,399.05 and qualifying orders 41,358.
-- Net merchandise revenue is not audited accounting revenue.
-- ------------------------------------------------------------

SELECT
	YEAR(f.invoice_datetime) AS sales_year,
	MONTH(f.invoice_datetime) AS sales_month,
	SUM(f.line_amount) AS net_merchandise_revenue,
	COUNT(DISTINCT CASE
		WHEN f.is_return = 0 THEN f.invoice
	END) AS sales_order_count
FROM dbo.fact_invoice_line AS f
INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
WHERE
	i.line_item_type = 'product'
	AND f.is_stock_adjustment = 0
GROUP BY
	YEAR(f.invoice_datetime),
	MONTH(f.invoice_datetime)
ORDER BY
	sales_year,
	sales_month;

-- ------------------------------------------------------------
-- 2. Comparable annual totals and year-over-year percentages
--
-- Source: reconstructed SQLQuery5.sql. Its yearly_summary CTE
-- and January-November filters are preserved. The next CTE and
-- percentage outputs are newly reconstructed, not recovered SQL.
-- Use the same months in 2010 and 2011 because December 2011 is partial.
-- LAG reads the previous available yearly row. With this explicit
-- two-year filter, 2011 compares with 2010; 2010 has no comparison.
-- Percentage change = 100 * (current - previous) / previous.
-- NULLIF returns NULL for a zero denominator instead of dividing by zero.
-- Net revenue per order retains returns in its numerator and uses
-- qualifying sales invoices as denominator: a returns-adjusted proxy,
-- not conventional gross AOV. Do not infer price/mix/return causes.
-- Historical Jan-Nov targets: revenue 8,377,737.81 / 8,572,828.10;
-- orders 19,000 / 18,080; changes about +2.33%, -4.84%, +7.54%.
-- These targets have not been reconciled to this saved reconstruction.
-- ------------------------------------------------------------

WITH yearly_summary AS (
	SELECT
		YEAR(f.invoice_datetime) AS sales_year,
		SUM(f.line_amount) AS net_merchandise_revenue,
		COUNT(DISTINCT CASE
			WHEN f.is_return = 0 THEN f.invoice
		END) AS sales_order_count
	FROM dbo.fact_invoice_line AS f
	INNER JOIN dbo.dim_item AS i
	ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_stock_adjustment = 0
		AND YEAR(f.invoice_datetime) IN (2010, 2011)
		AND MONTH(f.invoice_datetime) BETWEEN 1 AND 11
	GROUP BY
		YEAR(f.invoice_datetime)
),

yearly_comparison AS (
	SELECT
		sales_year,
		net_merchandise_revenue,
		sales_order_count,
		net_merchandise_revenue /
			NULLIF(sales_order_count, 0) AS net_revenue_per_order,
		LAG(net_merchandise_revenue) OVER (ORDER BY sales_year) AS previous_revenue,
		LAG(sales_order_count) OVER (ORDER BY sales_year) AS previous_order_count,
		LAG(net_merchandise_revenue / NULLIF(sales_order_count, 0))
			OVER (ORDER BY sales_year) AS previous_net_revenue_per_order
	FROM yearly_summary
)
SELECT
	sales_year,
	net_merchandise_revenue,
	sales_order_count,
	net_revenue_per_order,
	100.00 * (net_merchandise_revenue - previous_revenue) /
		NULLIF(previous_revenue, 0) AS revenue_yoy_pct,
	100.00 * (sales_order_count - previous_order_count) /
		NULLIF(previous_order_count, 0) AS orders_yoy_pct,
	100.00 * (net_revenue_per_order - previous_net_revenue_per_order) /
		NULLIF(previous_net_revenue_per_order, 0) AS net_revenue_per_order_yoy_pct
FROM yearly_comparison
ORDER BY sales_year;
