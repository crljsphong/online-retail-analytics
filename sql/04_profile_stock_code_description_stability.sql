-- Profile missing descriptions using other rows with the same stock code.
-- Read-only. Run after cleaning.


-- 1. Count known descriptions for each stock code with a missing description.
-- COUNT(DISTINCT description) ignores NULLs.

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


-- 2. Group affected stock codes by how many known descriptions they have.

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


-- 3. List stock codes with more than one known description.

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


-- 4. Classify affected codes by distinct known descriptions.
-- Zero means No Known Description, one means Stable Candidate, and two or more means Ambiguous.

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


-- 5. Count invoice lines with NULL descriptions by category. Section 4 counts stock codes.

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


-- 6. Inspect the sole known description for Stable Candidates.
-- A single description can still be an administrative note or error message.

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


-- 7. Compare descriptions for Ambiguous codes for formatting differences,
-- operational text, or genuinely different descriptions.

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


-- 8. Inspect one stock code and a related invoice at line level.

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


-- Leave missing descriptions as NULL. Stock code alone cannot establish a reliable description.