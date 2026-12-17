# Data reference and lineage

This reference covers the recorded dataset used in [Online Retail Analytics](../README.md). Raw and prepared files and original analytical deliverables remain private.

## Source and coverage

The source is Daqing Chen's [Online Retail II](https://archive.ics.uci.edu/dataset/502/online%2Bretail%2Bii), historical transactions from a UK-based online retailer from **1 December 2009 through 9 December 2011**. Prices and amounts are in GBP. The working copy was acquired via Kaggle. The exact acquisition URL and download date are unknown.

The workbook `online_retail_II.xlsx` has two worksheets. The CSV exports preserve eight fields in worksheet order: invoice, stock code, description, quantity, invoice datetime, price, customer ID, and country. The worksheet ranges overlap. Staging preserves which worksheet supplied each row.

## From workbook to report

1. **Source and prepared.** One recorded invoice line. Two worksheet exports, `2009_2010.csv` (525,461
   rows) and `2010_2011.csv` (541,910 rows). Recreated UTF-8 exports matched the retained prepared
   file hashes.

2. **Intermediate.** One CSV row. Temporary eight-column import helper. Each worksheet loads
   separately before transfer to staging.

3. **Staging.** One imported invoice line. 1,067,371 rows in `dbo.staging_online_retail`. The ninth
   field, `SourceSheet`, is set per transfer to `Year 2009-2010` or `Year 2010-2011`.

4. **Cleaned.** One retained invoice line. 1,033,019 rows in `dbo.cleaned_online_retail`. The
   reconciliation removed 34,335 duplicate copies and 17 test rows. Field names were standardized and
   return, stock-adjustment, and line-type fields added.

5. **Fact.** One cleaned invoice line. 1,033,019 rows in `dbo.fact_invoice_line`. Preserves invoice
   and timestamp, maps the four dimension keys, and stores signed line amount.

6. **Consumption.** Varies by question. SQL analyzes the star schema. Excel Power Query runs separate
   calculation logic on the same cleaned source. Power BI imports the fact and dimensions for the
   three report pages.

The recorded reconstruction used Excel **Save As > CSV UTF-8 (Comma delimited)** on one active worksheet at a time. The matching files used UTF-8 with BOM, CRLF, comma delimiters, standard CSV quoting, and month/day/year timestamps. The historical import command and exact original settings are unknown. See the [SQL execution guide](../sql/README.md) for prerequisites, row checkpoints, and execution boundaries.

## Physical model

![Invoice-line fact with primary and foreign keys and four related dimensions](../power-bi/images/star-schema.png)

`fact_invoice_line.invoice_line_key` is an `INT IDENTITY` primary key. Each fact row has a non-null foreign key to each dimension. The four constraints were enabled and trusted in the recorded build. One invoice can appear on multiple lines. Its identifier stays on the fact for grouping and document counts.

| SQL table | Primary key and grain | Rows |
| --- | --- | ---: |
| `dbo.dim_date` | `date_key INT` in YYYYMMDD form. One row per calendar date. | 739 |
| `dbo.dim_customer` | `customer_key INT IDENTITY`. One row per known source customer ID, plus Unknown Customer with key `-1`. | 5,941 |
| `dbo.dim_item` | `item_key INT IDENTITY`. One row per stock code, with its line type. | 5,129 |
| `dbo.dim_country` | `country_key INT IDENTITY`. One row per recorded transaction country. | 43 |

## Selected field dictionary

| Layer | Field | SQL type | Meaning |
| --- | --- | --- | --- |
| Staging | `SourceSheet` | `VARCHAR(20)` | Worksheet provenance assigned during import. |
| Cleaned | `source_sheet` | `VARCHAR(20)` | Preserved lineage. Excluded from the duplicate identity and omitted from the fact. |
| Cleaned and customer dimension | `customer_id` | `INT` | Source identifier. Null values remain null in cleaned data and in the Unknown Customer member. |
| Fact | `invoice` | `VARCHAR(20)` | Invoice identifier for grouping and distinct document counts. |
| Fact | `invoice_datetime` | `DATETIME2(7)` | Transaction timestamp. Its date selects the date dimension row. |
| Fact | `description` | `VARCHAR(255)` | Nullable line description. Descriptions can vary for a stock code. |
| Fact | `quantity`, `unit_price` | `INT`, `DECIMAL(10,2)` | Recorded signed quantity and price per unit in GBP. |
| Fact | `line_amount` | `DECIMAL(21,2)` | Signed quantity × unit price. Revenue measures also apply product and adjustment filters. |
| Cleaned and fact | `is_return`, `is_stock_adjustment` | `BIT` | Distinct classification flags. Both are non-null in the fact. |
| Item dimension | `stock_code`, `line_item_type` | `VARCHAR(20)` each | Item or administrative code and derived classification. |
| Date dimension | `full_date`, `month_name`, `day_name` | `DATE`, `VARCHAR(20)`, `VARCHAR(20)` | Calendar date and grouping labels. |

## Transformation and data quality

- **Duplicates and test rows.** The duplicate key uses invoice, stock code, description, quantity, invoice date, unit price, customer ID, and country. The `TEST%` stock-code filter removes non-business test records.
- **Flags and line types.** C-prefixed invoices set `is_return`. Negative quantities on non-C invoices set `is_stock_adjustment`. Stock-code rules classify lines as product, shipping, adjustment, discount, fee, sample, or gift voucher. Unexpected codes remain visible as null classifications for validation. All rows in the recorded cleaned table were classified.
- **Text quality.** The description-stability investigation led to retaining 4,274 missing descriptions without backfilling. The cleaning journal includes the Bank Charges whitespace correction. A separate historical encoding check found 79 affected description rows in each of staging, cleaned, and fact. The owner corrected the affected text, checked for residual corruption, and reconciled staging. The exact cause remains unverified. Script 00 describes the reconstructed UTF-8 import route. The public scripts exclude the separate historical repair batch.
- **Unknown customers.** Cleaned customer IDs remained null on 235,150 rows. The fact maps those rows to `customer_key = -1`. This preserves qualifying activity in overall results while the customer analysis excludes unidentified purchasers.

## Eligible analytical populations

- **Sales and orders** use product lines with stock adjustments excluded. Net product sales include signed flagged amounts. Sales Orders counts distinct invoices with qualifying non-return product lines.
- **Customer segments** include eligible identified purchasers. Band assignment uses historical qualifying non-return orders. Segmented net spending includes qualifying signed flagged amounts.
- **Returns and cancellations** use flagged qualifying product lines. The line share uses eligible rows, the document share uses qualifying sales orders plus flagged invoice count, and the value rate uses qualifying non-return product sales. [Measure definitions](../power-bi/README.md#metric-definitions)

## Interpretation limits

The series covers December 2009 only in 2009 and a partial December 2011. Year-over-year findings compare January to November in both 2010 and 2011. The data provides revenue without reliable costs for profit analysis. Unknown customers limit segmentation coverage. Frequency bands reflect observed order history and cannot establish loyalty, retention, or churn. Return flags can include administrative reversals. The records provide no verified original-sale links, reasons, or proof of completed refunds.

## Attribution and access

Chen, D. (2012). *Online Retail II* [Dataset]. UCI Machine Learning Repository. [DOI 10.24432/C5CG6D](https://doi.org/10.24432/C5CG6D). The dataset is licensed under CC BY 4.0. Use the official [UCI record](https://archive.ics.uci.edu/dataset/502/online%2Bretail%2Bii) for source access. The project keeps its source and prepared copies private. The [MIT License](../LICENSE) applies to original code and technical documentation where rights permit and excludes the dataset and third-party materials.
