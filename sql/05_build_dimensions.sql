-- Build and check the date, customer, item, and country dimensions.
-- Run after cleaning in 02_clean_transform.sql and checking in 03_validate_cleaned.sql.
-- Run in order on a fresh build. Each table must be absent before its CREATE statement.


-- 1. Build dim_date with one row per calendar date and a YYYYMMDD key.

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

-- The initial load uses the session's weekday numbering. Apply the correction after loading.

-- The recursive CTE generates one row per day. MAXRECURSION 1000
-- covers the date range, which exceeds SQL Server's default limit of 100.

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

-- Recalculate weekday values from the initial load using Monday = 1.
-- DATEFIRST applies to this session. Saturday and Sunday become 6 and 7.

SET DATEFIRST 1;

UPDATE dbo.dim_date
SET weekday_number = DATEPART(WEEKDAY, full_date),
    is_weekend = CASE WHEN DATEPART(WEEKDAY, full_date) IN (6, 7)
                      THEN 1 ELSE 0 END;

-- Expect 739 dates from 2009-12-01 through 2011-12-09.

SELECT COUNT(*) AS date_count, MIN(full_date) AS first_date,
       MAX(full_date) AS last_date
FROM dbo.dim_date;


-- 2. Build dim_customer with one member per known customer ID.
-- IDENTITY_INSERT reserves key -1 for Unknown Customer, whose source ID stays NULL.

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

-- Expect 5,940 known customers and one Unknown Customer.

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

-- Expect no duplicate known customer IDs.

SELECT customer_id, COUNT(*) AS duplicate_count
FROM dbo.dim_customer
WHERE customer_id IS NOT NULL
GROUP BY customer_id
HAVING COUNT(*) > 1;


-- 3. Build dim_item. The cleaned data has one line-item type per stock code,
-- so DISTINCT on that pair yields one row per code. Descriptions vary by invoice line.

CREATE TABLE dbo.dim_item (
    item_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    stock_code VARCHAR(20) NOT NULL,
    line_item_type VARCHAR(20) NOT NULL
);

INSERT INTO dbo.dim_item (stock_code, line_item_type)
SELECT DISTINCT stock_code, line_item_type
FROM dbo.cleaned_online_retail;

-- Expect 5,129 item rows, zero missing codes or types, and no duplicate codes.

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


-- 4. Build dim_country from transaction countries. The cleaned data has no NULL countries.

CREATE TABLE dbo.dim_country (
    country_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    country_name VARCHAR(100) NOT NULL
);

INSERT INTO dbo.dim_country (country_name)
SELECT DISTINCT country
FROM dbo.cleaned_online_retail;

-- Expect 43 countries, with no NULLs or duplicates.

SELECT COUNT(DISTINCT country) AS source_countries
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS country_count
FROM dbo.dim_country;

SELECT COUNT(*) AS null_country_count
FROM dbo.dim_country
WHERE country_name IS NULL;

-- ROW_NUMBER identifies any extra rows for a country. Expect no results.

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
