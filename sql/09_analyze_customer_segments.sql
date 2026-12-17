-- Group identified purchasers by observed order frequency and compare their net spending.
-- Run against the populated star schema in the OnlineRetail database.


-- 1. Purchase-frequency distribution.
-- Count distinct non-return product invoices per identified customer, excluding stock adjustments.
-- The CTE gives one row per customer, so the outer COUNT(*) counts customers in each order-count group.
-- Baseline: 5,853 purchasers, 36,597 orders, and 4,234 repeat purchasers (72.34%).
-- Repeat counts describe observed purchase history. Measuring loyalty, retention, or churn needs other evidence.

WITH customer_order_counts AS (
	SELECT
		c.customer_id,
		COUNT(DISTINCT f.invoice) AS sales_order_count
	FROM dbo.fact_invoice_line AS f
	LEFT JOIN dbo.dim_customer AS c
ON f.customer_key = c.customer_key
	INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_return = 0
		AND f.is_stock_adjustment = 0
		AND c.customer_id IS NOT NULL
	GROUP BY c.customer_id
)
SELECT
	sales_order_count,
	COUNT(*) AS customer_count
FROM customer_order_counts
GROUP BY sales_order_count
ORDER BY sales_order_count;

-- 2. Frequency segments and spending.
-- Keep product lines and exclude stock adjustments before grouping by customer.
-- Exclude Unknown Customer (key -1) and use HAVING to require a qualifying purchase.
-- The conditional count excludes return invoices from order totals while SUM retains signed returns.
-- SUM(...) OVER () totals the displayed segments. Customer shares use all eligible identified purchasers.
-- Spending shares use those same purchasers' net product spending. Negative totals can put
-- a segment's share below 0% or above 100%. NULLIF handles a zero total.

WITH customer_metrics AS (
	SELECT
		c.customer_id,
		COUNT(DISTINCT CASE
			WHEN f.is_return = 0 THEN f.invoice
			END) AS sales_order_count,
		SUM(f.line_amount) AS total_spending
	FROM dbo.fact_invoice_line AS f
	INNER JOIN dbo.dim_customer AS c
ON f.customer_key = c.customer_key
	INNER JOIN dbo.dim_item AS i
ON f.item_key = i.item_key
	WHERE
		i.line_item_type = 'product'
		AND f.is_stock_adjustment = 0
		AND c.customer_key <> -1
	GROUP BY c.customer_id
	HAVING SUM(CASE
		WHEN f.is_return = 0 THEN 1 ELSE 0
		END) > 0
),

customer_segments AS (
	SELECT
		customer_id,
		sales_order_count,
		total_spending,
		CASE
			WHEN sales_order_count = 1 THEN 'One-time'
			WHEN sales_order_count BETWEEN 2 AND 3 THEN 'Low-frequency repeat'
			WHEN sales_order_count BETWEEN 4 AND 10 THEN 'Moderate-frequency repeat'
			WHEN sales_order_count >= 11 THEN 'High-frequency repeat'
		END AS frequency_group
	FROM customer_metrics
),

customer_percentage AS (
	SELECT
		frequency_group,
		COUNT(customer_id) AS customer_count,
		AVG(total_spending) AS avg_total_spending,
		SUM(total_spending) AS group_total_spending
	FROM customer_segments
	GROUP BY frequency_group
)

SELECT
	frequency_group,
	customer_count,
	group_total_spending,
	avg_total_spending,
	100.00 * customer_count /
		NULLIF(SUM(customer_count) OVER (), 0) AS customer_share_pct,
	100.00 * group_total_spending /
		NULLIF(SUM(group_total_spending) OVER (), 0) AS spending_share_pct
FROM customer_percentage
ORDER BY frequency_group;
