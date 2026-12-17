-- ============================================================
-- 04_profile_stock_code_description_stability.sql
-- Purpose:
-- Investigate whether NULL descriptions in
-- dbo.cleaned_online_retail can be safely backfilled using
-- other rows with the same stock_code.
--
-- Investigation approach:
-- 1. Identify stock codes that contain at least one NULL
--    description.
-- 2. Count how many known descriptions exist for each affected
--    stock code.
-- 3. Examine the distribution of description stability.
-- 4. Classify affected stock codes as:
--       - No Known Description
--       - Stable Candidate
--       - Ambiguous
-- 5. Count NULL-description rows within those categories.
-- 6. Inspect ambiguous and stable candidates manually before
--    deciding whether backfilling is safe.
--
-- Final project decision:
-- Retain NULL descriptions rather than backfill by stock_code.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Count known descriptions for each stock code that has at
--    least one NULL description
--
-- COUNT(DISTINCT description) ignores NULL values, so this
-- measures how many known non-NULL descriptions are available
-- elsewhere for each affected stock code.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
)

SELECT
    stock_code,
    distinct_description_count
FROM distinct_stock_code
ORDER BY
    distinct_description_count DESC,
    stock_code;


-- ------------------------------------------------------------
-- 2. Show the distribution of known-description counts
--
-- This answers:
-- How many affected stock codes have zero, one, two, three,
-- or more known descriptions?
--
-- Interpretation:
-- 0 = no description is available for backfill
-- 1 = possible stable candidate
-- >1 = potentially ambiguous
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
)

SELECT
    distinct_description_count,
    COUNT(*) AS stock_code_count
FROM distinct_stock_code
GROUP BY
    distinct_description_count
ORDER BY
    distinct_description_count;


-- ------------------------------------------------------------
-- 3. Identify ambiguous stock codes
--
-- These stock codes have more than one known description.
-- They should not be automatically backfilled without further
-- investigation.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
)

SELECT
    stock_code,
    distinct_description_count
FROM distinct_stock_code
WHERE distinct_description_count > 1
ORDER BY
    distinct_description_count DESC,
    stock_code;


-- ------------------------------------------------------------
-- 4. Classify affected stock codes by description stability
--
-- No Known Description:
--     No non-NULL description exists for the stock code.
--
-- Stable Candidate:
--     Exactly one known description exists.
--     This makes the code a possible backfill candidate, but
--     does not prove that the known description is reliable.
--
-- Ambiguous:
--     More than one known description exists.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
),

distinct_null_description_category_cte AS (
    SELECT
        stock_code,
        distinct_description_count,
        CASE
            WHEN distinct_description_count = 0 THEN 'No Known Description'
            WHEN distinct_description_count = 1 THEN 'Stable Candidate'
            WHEN distinct_description_count > 1 THEN 'Ambiguous'
            ELSE NULL
        END AS distinct_null_description_category
    FROM distinct_stock_code
)

SELECT
    distinct_null_description_category,
    COUNT(*) AS stock_code_count
FROM distinct_null_description_category_cte
GROUP BY
    distinct_null_description_category
ORDER BY
    distinct_null_description_category;


-- ------------------------------------------------------------
-- 5. Count NULL-description rows by stability category
--
-- Unlike the previous query, which counts stock codes, this
-- counts the actual transaction rows whose description is NULL.
--
-- This shows how much of the missing-description problem falls
-- into each stability category.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
),

distinct_null_description_category_cte AS (
    SELECT
        stock_code,
        distinct_description_count,
        CASE
            WHEN distinct_description_count = 0 THEN 'No Known Description'
            WHEN distinct_description_count = 1 THEN 'Stable Candidate'
            WHEN distinct_description_count > 1 THEN 'Ambiguous'
            ELSE NULL
        END AS distinct_null_description_category
    FROM distinct_stock_code
)

SELECT
    d.distinct_null_description_category,
    COUNT(*) AS row_total
FROM dbo.cleaned_online_retail AS c
INNER JOIN distinct_null_description_category_cte AS d
    ON c.stock_code = d.stock_code
WHERE c.description IS NULL
GROUP BY
    d.distinct_null_description_category
ORDER BY
    d.distinct_null_description_category;


-- ------------------------------------------------------------
-- 6. Inspect known descriptions for Stable Candidates
--
-- A stock code having exactly one known description does not
-- automatically mean that the description is suitable for
-- backfilling.
--
-- This query exposes the actual known description so it can be
-- reviewed for product names, administrative notes, error text,
-- or other operational values.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
),

distinct_null_description_category_cte AS (
    SELECT
        stock_code,
        distinct_description_count,
        CASE
            WHEN distinct_description_count = 0 THEN 'No Known Description'
            WHEN distinct_description_count = 1 THEN 'Stable Candidate'
            WHEN distinct_description_count > 1 THEN 'Ambiguous'
            ELSE NULL
        END AS distinct_null_description_category
    FROM distinct_stock_code
)

SELECT DISTINCT
    c.stock_code,
    c.description,
    d.distinct_null_description_category
FROM dbo.cleaned_online_retail AS c
INNER JOIN distinct_null_description_category_cte AS d
    ON c.stock_code = d.stock_code
WHERE d.distinct_null_description_category = 'Stable Candidate'
    AND c.description IS NOT NULL
ORDER BY
    c.stock_code;


-- ------------------------------------------------------------
-- 7. Inspect descriptions for Ambiguous stock codes
--
-- This exposes the competing descriptions associated with
-- stock codes that have more than one known description.
--
-- Manual inspection helps determine whether differences are
-- caused by formatting, administrative/error notes, or genuine
-- differences in the underlying item description.
-- ------------------------------------------------------------

WITH stock_code_null_description AS (
    SELECT DISTINCT
        stock_code
    FROM dbo.cleaned_online_retail
    WHERE description IS NULL
),

distinct_stock_code AS (
    SELECT
        c.stock_code,
        COUNT(DISTINCT c.description) AS distinct_description_count
    FROM dbo.cleaned_online_retail AS c
    INNER JOIN stock_code_null_description AS d
        ON c.stock_code = d.stock_code
    GROUP BY
        c.stock_code
),

distinct_null_description_category_cte AS (
    SELECT
        stock_code,
        distinct_description_count,
        CASE
            WHEN distinct_description_count = 0 THEN 'No Known Description'
            WHEN distinct_description_count = 1 THEN 'Stable Candidate'
            WHEN distinct_description_count > 1 THEN 'Ambiguous'
            ELSE NULL
        END AS distinct_null_description_category
    FROM distinct_stock_code
)

SELECT DISTINCT
    c.stock_code,
    c.description,
    d.distinct_description_count
FROM dbo.cleaned_online_retail AS c
INNER JOIN distinct_null_description_category_cte AS d
    ON c.stock_code = d.stock_code
WHERE d.distinct_null_description_category = 'Ambiguous'
ORDER BY
    d.distinct_description_count DESC,
    c.stock_code,
    c.description;


-- ------------------------------------------------------------
-- 8. Example targeted manual investigation
--
-- These queries were used during exploration to inspect one
-- stock code and one related invoice in more detail.
--
-- They are retained as examples of the row-level investigation
-- method rather than as general profiling logic.
-- ------------------------------------------------------------

SELECT DISTINCT
    invoice,
    stock_code,
    description,
    price,
    quantity,
    customer_id,
    is_stock_adjustment
FROM dbo.cleaned_online_retail
WHERE stock_code = '23084';


SELECT
    invoice,
    stock_code,
    description,
    price,
    quantity,
    customer_id,
    is_stock_adjustment
FROM dbo.cleaned_online_retail
WHERE invoice = '560986';


-- ============================================================
-- Investigation conclusion
--
-- The profiling showed that stock-code-based description
-- backfilling is not sufficiently reliable:
--
-- - Some affected stock codes have no known description.
-- - Some have multiple known descriptions.
-- - Even stock codes with only one known description can
--   contain operational or administrative text rather than a
--   trustworthy product description.
--
-- Accepted treatment:
-- Leave NULL descriptions unchanged and handle them explicitly
-- in downstream analysis where description-level reporting is
-- required.
-- ============================================================