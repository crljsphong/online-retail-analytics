-- ============================================================
-- 05_build_dimensions.sql
-- Purpose:
-- Record how we created, loaded, and checked the four Phase 2
-- dimensions in SQL Server Management Studio (SSMS).
--
-- Prerequisite: dbo.cleaned_online_retail has completed Phase 1.
-- Run the CREATE and INSERT steps in order on a fresh build only.
-- Do not rerun them against the existing populated dimensions:
-- CREATE TABLE will fail and repeated INSERTs could duplicate rows.
--
-- Provenance: The steps and recorded results come from the project
-- BUILD LOG and Phase 2 task. The date INSERT comes from the restored
-- SQLQuery2.sql, with formatting adjusted for this journal. The exact
-- dimension CREATE TABLE text is unavailable. No SQL was executed
-- during this journal update.
-- ============================================================


-- ------------------------------------------------------------
-- 1. Build dim_date: one row for each calendar date
--
-- The smart date_key is YYYYMMDD, so 2009-12-01 becomes 20091201.
-- PRIMARY KEY makes it the official unique row identifier.
-- It is calculated from the date, so IDENTITY is not needed.
-- ------------------------------------------------------------

CREATE TABLE dbo.dim_date (
    date_key INT NOT NULL PRIMARY KEY,
    full_date DATE NOT NULL,
    year_number SMALLINT NOT NULL,
    quarter_number TINYINT NOT NULL,
    month_number TINYINT NOT NULL,
    month_name VARCHAR(20) NOT NULL,
    day_of_month TINYINT NOT NULL,
    day_name VARCHAR(20) NOT NULL,
    weekday_number TINYINT NOT NULL,
    is_weekend BIT NOT NULL
);

-- Our first load used the session's default weekday numbering.
-- That gave us incorrect weekday numbers and weekend flags.
-- The correction follows the original load below, in the same
-- order as the learning process.

-- The anchor starts on 2009-12-01. The recursive member adds one
-- day at a time and stops after 2011-12-09. SQL Server normally
-- stops recursion after 100 levels, so this query needs 1000.
-- The nested CONVERT with style 112 creates the YYYYMMDD key.
-- The query below preserves the logic in the restored SQLQuery2.sql.

WITH date_cte AS (
    SELECT CAST('2009-12-01' AS DATE) AS calendar_date
    UNION ALL
    SELECT DATEADD(DAY, 1, calendar_date)
    FROM date_cte
    WHERE calendar_date < '2011-12-09'
)
INSERT INTO dbo.dim_date (
    date_key, full_date, year_number, quarter_number, month_number,
    month_name, day_of_month, day_name, weekday_number, is_weekend
)
SELECT
    CONVERT(INT, CONVERT(VARCHAR(8), calendar_date, 112)) AS date_key,
    calendar_date AS full_date,
    YEAR(calendar_date) AS year_number,
    DATEPART(QUARTER, calendar_date) AS quarter_number,
    MONTH(calendar_date) AS month_number,
    DATENAME(MONTH, calendar_date) AS month_name,
    DAY(calendar_date) AS day_of_month,
    DATENAME(WEEKDAY, calendar_date) AS day_name,
    DATEPART(WEEKDAY, calendar_date) AS weekday_number,
    CASE
        WHEN DATEPART(WEEKDAY, calendar_date) > 5 THEN 1
        ELSE 0
    END AS is_weekend
FROM date_cte
OPTION (MAXRECURSION 1000);

-- Historical correction: SET DATEFIRST 1 makes Monday = 1 and
-- Sunday = 7 for this session. We then recalculated the values
-- already loaded. The exact original UPDATE text is unavailable;
-- this is a reconstructed equivalent.

SET DATEFIRST 1;

UPDATE dbo.dim_date
SET weekday_number = DATEPART(WEEKDAY, full_date),
    is_weekend = CASE WHEN DATEPART(WEEKDAY, full_date) IN (6, 7)
                      THEN 1 ELSE 0 END;

-- Recorded result: 739 rows, from 2009-12-01 through 2011-12-09.

SELECT COUNT(*) AS date_count, MIN(full_date) AS first_date,
       MAX(full_date) AS last_date
FROM dbo.dim_date;


-- ------------------------------------------------------------
-- 2. Build dim_customer: one real customer per non-NULL ID,
--    plus one Unknown Customer member
--
-- IDENTITY generates new surrogate numbers for ordinary inserts.
-- PRIMARY KEY enforces uniqueness. We temporarily enable
-- IDENTITY_INSERT to reserve key -1 for the Unknown Customer.
-- ------------------------------------------------------------

CREATE TABLE dbo.dim_customer (
    customer_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    customer_id INT NULL
);

SET IDENTITY_INSERT dbo.dim_customer ON;

INSERT INTO dbo.dim_customer (customer_key, customer_id)
VALUES (-1, NULL);

SET IDENTITY_INSERT dbo.dim_customer OFF;

INSERT INTO dbo.dim_customer (customer_id)
SELECT DISTINCT customer_id
FROM dbo.cleaned_online_retail
WHERE customer_id IS NOT NULL;

-- Recorded result: 5,940 real customers plus the Unknown Customer
-- equals 5,941 rows. Exactly one customer_id is NULL.

SELECT COUNT(DISTINCT customer_id) AS source_real_customers
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS customer_count
FROM dbo.dim_customer;

SELECT COUNT(*) AS unknown_customer_count
FROM dbo.dim_customer
WHERE customer_key = -1 AND customer_id IS NULL;

SELECT COUNT(*) AS null_customer_id_count
FROM dbo.dim_customer
WHERE customer_id IS NULL;

-- Recorded result: no repeated non-NULL customer IDs.

SELECT customer_id, COUNT(*) AS duplicate_count
FROM dbo.dim_customer
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1;


-- ------------------------------------------------------------
-- 3. Build dim_item: one row per stock_code
--
-- DISTINCT applies to the (stock_code, line_item_type) pair.
-- The accepted source had one stable type per stock code.
-- Description stays on the fact because it varies by invoice line.
-- ------------------------------------------------------------

CREATE TABLE dbo.dim_item (
    item_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    stock_code VARCHAR(20) NOT NULL,
    line_item_type VARCHAR(20) NOT NULL
);

INSERT INTO dbo.dim_item (stock_code, line_item_type)
SELECT DISTINCT stock_code, line_item_type
FROM dbo.cleaned_online_retail;

-- Recorded result: 5,129 rows; no NULL stock codes or types;
-- no repeated stock codes.

SELECT COUNT(DISTINCT stock_code) AS source_stock_codes
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS item_count
FROM dbo.dim_item;

SELECT COUNT(*) AS null_item_value_count
FROM dbo.dim_item
WHERE stock_code IS NULL OR line_item_type IS NULL;

SELECT stock_code, COUNT(*) AS duplicate_count
FROM dbo.dim_item
GROUP BY stock_code
HAVING COUNT(*) > 1;


-- ------------------------------------------------------------
-- 4. Build dim_country: one row per distinct transaction country
--
-- No Unknown Country member was needed because the cleaned source
-- had no NULL country values.
-- ------------------------------------------------------------

CREATE TABLE dbo.dim_country (
    country_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    country_name VARCHAR(100) NOT NULL
);

INSERT INTO dbo.dim_country (country_name)
SELECT DISTINCT country
FROM dbo.cleaned_online_retail;

-- Recorded result: 43 rows; no NULL or repeated country names.

SELECT COUNT(DISTINCT country) AS source_countries
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS country_count
FROM dbo.dim_country;

SELECT COUNT(*) AS null_country_count
FROM dbo.dim_country
WHERE country_name IS NULL;

-- The historical duplicate check used ROW_NUMBER by country name.
-- Its exact text is unavailable; this is the same check in a
-- readable form. Recorded result: no rows with country_row > 1.

;WITH numbered_countries AS (
    SELECT country_name,
           ROW_NUMBER() OVER (
               PARTITION BY country_name ORDER BY country_key
           ) AS country_row
    FROM dbo.dim_country
)
SELECT country_name, country_row
FROM numbered_countries
WHERE country_row > 1;
