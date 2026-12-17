-- ============================================================
-- 10_analyze_returns_cancellations.sql
-- Purpose:
-- Measure product return/cancellation lines, signed values, and
-- distinct invoice-document shares without changing business rules.
--
-- Prerequisite: the accepted OnlineRetail star schema is populated.
-- Select the OnlineRetail database in SSMS before running.
-- Read-only: SELECT queries only; no build or data changes.
--
-- Provenance: SQLQuery3.sql is a supplied working query; its exact
-- original execution provenance is not independently established.
-- SQLQuery6.sql is reconstructed, not a verified executed original.
-- Section 1 exposes the summary already calculated inside SQLQuery3.
-- No new return figures or completed business findings are claimed.
-- Static review only on 2026-11-03. SQL Server execution and
-- reconciliation of these saved versions are pending.
-- Historical documented results are comparison targets, not
-- evidence that these exact files have already produced them.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Product line counts and signed amounts by return flag
--
-- Source: the return_summary CTE from SQLQuery3.sql. Its grouped
-- counts and amounts are exposed as a separate inspection result.
-- Read is_return as the accepted C-prefixed invoice flag, not proof
-- of a physical return or a matched reversal of an original sale.
-- Keep signed amounts visible before interpreting ABS percentages.
-- Product lines only; stock adjustments and non-product types excluded.
-- Phase 1's 19,100 return rows cover all line types and must not be
-- silently used as the product-only return count.
-- ------------------------------------------------------------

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

-- ------------------------------------------------------------
-- 2. Return-line share and return-value ratio
--
-- Source: SQLQuery3.sql; original numerator/denominator logic retained.
-- return_line_pct = flagged return lines / all eligible product lines.
-- return_value_pct = ABS(net signed flagged amount) / signed amount
-- on non-return lines. ABS is applied AFTER summing, as in the source;
-- this is not SUM(ABS(line_amount)), a refund count, or an order rate.
-- The value denominator is non-return sales-line value, not net
-- merchandise revenue. Offsetting flagged amounts affect the numerator.
-- NULLIF guards zero denominators; an empty population yields NULL.
-- Only formatting, FROM capitalization, qualification of the fact
-- flag, and zero-denominator guards differ from the supplied query.
-- ------------------------------------------------------------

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

-- ------------------------------------------------------------
-- 3. Distinct invoice documents and their shares
--
-- Source: reconstructed SQLQuery6.sql; add only a NULLIF guard.
-- COUNT(DISTINCT invoice) counts documents within each flag group.
-- Denominator is the sum of those grouped document counts. In the
-- accepted model the invoice prefix defines a single return flag,
-- so groups are disjoint. If an invoice appears in both groups,
-- this denominator would not be a global distinct-invoice count.
-- This share is not returned orders / original sales orders, nor
-- the probability that a sales invoice was later returned.
-- No link to an original sales invoice is established by this query.
-- The decimal literal avoids integer division. No invoice results
-- have been verified for this reconstructed text.
-- ------------------------------------------------------------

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
