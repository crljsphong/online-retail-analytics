-- ============================================================
-- 09_analyze_customer_segments.sql
-- Purpose:
-- Describe identifiable-customer purchase frequency, then compare
-- customer counts and signed net spending across frequency groups.
--
-- Prerequisite: the accepted OnlineRetail star schema is populated.
-- Select the OnlineRetail database in SSMS before running.
-- Read-only: SELECT queries only; no build or data changes.
--
-- Provenance: current SQLQuery1.sql and SQLQuery2.sql are supplied
-- working files. Their exact original execution provenance is not
-- independently established. Their shared CTE logic is consolidated.
-- Section 1 restores the query already preserved in the local
-- PHASE 3 ANALYSIS.md; it is not one of the ten supplied files.
-- Static review only on 2026-11-03. SQL Server execution and
-- reconciliation of these saved versions are pending.
-- Historical documented results are comparison targets, not
-- evidence that these exact files have already produced them.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Purchase-frequency distribution
--
-- Source: the recorded query in documentation/PHASE 3 ANALYSIS.md.
-- Fact keys join to dimensions because customer_id and line_item_type
-- are dimension attributes, not direct fact columns.
-- Count distinct qualifying sales invoices per identifiable customer.
-- The outer COUNT(*) counts customers because the CTE has one row
-- per customer. Unknown Customer is not one real purchasing person.
-- Historical targets: sum(customer_count) = 5,853; sum of
-- sales_order_count * customer_count = 36,597. Customers with >= 2
-- orders total 4,234 (72.34% observed repeat rate, not retention).
-- Do not treat the mean as the order count of a typical individual.
-- ------------------------------------------------------------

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

-- ------------------------------------------------------------
-- 2. Frequency segments, spending totals, averages, and shares
--
-- Sources: supplied SQLQuery1.sql and SQLQuery2.sql. They repeat
-- customer_metrics and customer_segments; calculate them once here
-- and expose both original result sets' measures in one result.
-- Preserve the supplied four frequency bands as descriptive groups;
-- these are not externally validated customer-value segments.
-- CASE inside COUNT counts sales invoices without removing signed
-- return lines from total_spending. HAVING retains customers with
-- at least one qualifying purchase; return-only customers are excluded.
-- Thus total_spending is signed net product spending for this
-- purchaser population, not gross spending or all-customer revenue.
-- c.customer_key <> -1 preserves the source Unknown exclusion.
-- In the accepted dimension, only key -1 has NULL customer_id.
-- SUM(...) OVER () supplies the total across all displayed segments.
-- Customer-share denominator: identifiable purchasing customers.
-- Spending-share denominator: signed net spending of these same
-- purchasers, not the whole 18,927,399.05 merchandise-revenue total.
-- NULLIF is the only arithmetic guard added: zero totals yield NULL.
-- Negative net spending can give negative or >100% spending shares;
-- do not relabel those as gross sales shares. No segment results
-- are claimed here. Alphabetical ordering from SQLQuery1 is retained.
-- ------------------------------------------------------------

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
