-- Build the invoice-line fact table after cleaning and loading all four dimensions.
-- Run in order on a fresh build with the fact table absent.


-- 1. Create one fact row per recorded invoice line. An invoice can span several lines,
-- so use a generated key for each row. Add the dimension constraints after checking the load.

CREATE TABLE dbo.fact_invoice_line (
    invoice_line_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    date_key INT NOT NULL,
    customer_key INT NOT NULL,
    item_key INT NOT NULL,
    country_key INT NOT NULL,
    invoice VARCHAR(20) NOT NULL,
    invoice_datetime DATETIME2(7) NOT NULL,
    description VARCHAR(255) NULL,
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    is_return BIT NOT NULL,
    is_stock_adjustment BIT NOT NULL,
    line_amount DECIMAL(21,2) NOT NULL
);


-- 2. Load facts and look up the four dimension keys. Match dates without the time,
-- but keep the full invoice timestamp on the fact.
-- LEFT JOIN keeps unmatched source rows visible during the load. Missing required keys fail the insert.
-- CASE assigns -1 only when the source customer ID is NULL and keeps the join on simple equality.
-- Store signed quantity times unit price. Revenue queries apply their own eligibility rules.

INSERT INTO dbo.fact_invoice_line (
    date_key, customer_key, item_key, country_key,
    invoice, invoice_datetime, description, quantity,
    unit_price, is_return, is_stock_adjustment, line_amount
)
SELECT
    ddate.date_key,
    CASE
        WHEN c.customer_id IS NULL THEN -1
        ELSE dcustomer.customer_key
    END AS customer_key,
    ditem.item_key,
    dcountry.country_key,
    c.invoice,
    c.invoice_date AS invoice_datetime,
    c.description,
    c.quantity,
    c.price AS unit_price,
    c.is_return,
    c.is_stock_adjustment,
    c.quantity * c.price AS line_amount
FROM dbo.cleaned_online_retail AS c
LEFT JOIN dbo.dim_date AS ddate
    ON CAST(c.invoice_date AS DATE) = ddate.full_date
LEFT JOIN dbo.dim_customer AS dcustomer
    ON c.customer_id = dcustomer.customer_id
LEFT JOIN dbo.dim_item AS ditem
    ON c.stock_code = ditem.stock_code
LEFT JOIN dbo.dim_country AS dcountry
    ON c.country = dcountry.country_name;


-- 3. Check the load before adding foreign keys. Expect 1,033,019 rows in source and fact.

SELECT COUNT(*) AS cleaned_source_rows
FROM dbo.cleaned_online_retail;

SELECT COUNT(*) AS fact_rows
FROM dbo.fact_invoice_line;

-- Expect zero NULL dimension keys.

SELECT COUNT(*) AS rows_with_null_dimension_key
FROM dbo.fact_invoice_line
WHERE date_key IS NULL
   OR customer_key IS NULL
   OR item_key IS NULL
   OR country_key IS NULL;

-- A NULL key on the dimension side of a LEFT JOIN means no match. Expect zero for each dimension.

SELECT COUNT(*) AS unmatched_date_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_date AS d ON d.date_key = f.date_key
WHERE d.date_key IS NULL;

SELECT COUNT(*) AS unmatched_customer_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_customer AS d ON d.customer_key = f.customer_key
WHERE d.customer_key IS NULL;

SELECT COUNT(*) AS unmatched_item_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_item AS d ON d.item_key = f.item_key
WHERE d.item_key IS NULL;

SELECT COUNT(*) AS unmatched_country_rows
FROM dbo.fact_invoice_line AS f
LEFT JOIN dbo.dim_country AS d ON d.country_key = f.country_key
WHERE d.country_key IS NULL;

-- Expect 235,150 fact rows mapped to Unknown Customer.

SELECT COUNT(*) AS unknown_customer_fact_rows
FROM dbo.fact_invoice_line
WHERE customer_key = -1;


-- 4. Add the four foreign keys after checking the loaded rows.

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_date
FOREIGN KEY (date_key) REFERENCES dbo.dim_date (date_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_customer
FOREIGN KEY (customer_key) REFERENCES dbo.dim_customer (customer_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_item
FOREIGN KEY (item_key) REFERENCES dbo.dim_item (item_key);

ALTER TABLE dbo.fact_invoice_line
ADD CONSTRAINT FK_fact_invoice_line_dim_country
FOREIGN KEY (country_key) REFERENCES dbo.dim_country (country_key);

-- Run 07_validate_star_schema.sql after adding the constraints.
