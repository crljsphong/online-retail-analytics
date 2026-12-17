-- Review monthly revenue and orders, then compare the same months in 2010 and 2011.
-- Run against the populated star schema in the OnlineRetail database.


-- 1. Monthly net merchandise revenue and qualifying sales orders.
-- Include signed returns in revenue. Count distinct invoices only on non-return lines.
-- Include customers with or without an ID. Use product lines and exclude stock adjustments.
-- The series has 25 months, including partial December 2011.
-- Baseline: GBP 18,927,399.05 in net merchandise revenue and 41,358 qualifying orders.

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

-- 2. Compare January-November in both years because December 2011 is incomplete.
-- LAG gives 2011 its 2010 comparison. The first year has no comparison.
-- NULLIF leaves ratios and percentage changes NULL when the denominator is zero.
-- Net revenue per order divides signed product revenue by qualifying sales orders.
-- It includes the effect of returns. Calculating profit also requires cost data.
-- Jan-Nov baseline (2010, then 2011): GBP 8,377,737.81 and GBP 8,572,828.10
-- in net revenue, with 19,000 and 18,080 orders. Changes are +2.33% in revenue,
-- -4.84% in orders, and +7.54% in net revenue per order.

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
