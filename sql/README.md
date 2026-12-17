# SQL workflow and reproducibility

The SQL scripts preserve the development and analysis sequence for [Online Retail Analytics](../README.md). SQL Server stores and processes the data. SSMS is the client used for manual execution.

## Prerequisites

- Use SQL Server 2017 or later on Windows for Script 00's CSV import. For the historical analysis scripts, select the intended `OnlineRetail` database containing the verified star schema.
- For a rebuild attempt, select a fresh, empty, disposable database with the target tables absent. Confirm the database before each build or data-changing step. Build scripts create tables, insert rows, alter schema, and update or delete data.
- Prepare both worksheet exports as `2009_2010.csv` and `2010_2011.csv`, using the eight source columns in worksheet order, UTF-8 CSV with BOM, comma delimiters, and CRLF line endings. The source workbook and prepared exports are private. The [data reference](../docs/data-reference.md) identifies the official source, export procedure, and lineage.
- Replace both `<CSV_FOLDER>` placeholders in Script 00 with an absolute folder path readable by SQL Server. Confirm table-management and bulk-load permissions. Verify `dateformat mdy` with `DBCC USEROPTIONS`. The tested session was `us_english`. Use a database collation that can store the source characters in `VARCHAR`, including £. The English session also keeps text month/day labels consistent with the documented build.

## Script map

1. [00 Load staging](00_load_staging.sql). Bulk-loads one worksheet CSV at a time into the
   eight-column helper, then explicitly transfers the rows to nine-column staging with a worksheet
   label. Contains helper `TRUNCATE` and final `DROP`.

2. [01 Build cleaned base](01_build_cleaned_base.sql). Creates and populates the cleaned base from
   staging, standardizing column names and retaining source-sheet lineage.

3. [02 Clean and transform](02_clean_transform.sql). Deletes duplicate copies and test lines from the
   cleaned table, adds and populates the flags and line type, and corrects a documented leading space
   in Bank Charges descriptions.

4. [03 Validate cleaned data](03_validate_cleaned.sql). Read-only reconciliation of row counts,
   duplicate/test removal, flags, classifications, and intentionally retained nulls.

5. [04 Profile description stability](04_profile_stock_code_description_stability.sql). Optional
   read-only investigation after cleaning. It includes a historical targeted diagnostic. The accepted
   decision retains missing descriptions.

6. [05 Build dimensions](05_build_dimensions.sql). Builds and checks the date, customer, item, and
   country dimensions after cleaned validation. Includes fixed calendar bounds, a historical
   weekday/weekend correction, and an explicit Unknown Customer member.

7. [06 Build fact](06_build_fact.sql). Loads one fact row per cleaned line using the four populated
   dimensions. Checks the load before adding foreign key constraints.

8. [07 Validate star schema](07_validate_star_schema.sql). Read-only checks of row counts, keys,
   stored line amounts, and constraint status after the fact build.

9. [08 Analyze revenue and orders](08_analyze_revenue_orders.sql). Read-only monthly sales and
   qualifying orders, plus matched January to November comparisons.

10. [09 Analyze customer segments](09_analyze_customer_segments.sql). Read-only purchase frequency,
    segment sizes, and signed net spending for eligible identified purchasers.

11. [10 Analyze returns and cancellations](10_analyze_returns_cancellations.sql). Read-only signed
    flagged values, line/document counts, and value and activity rates on qualifying products.

12. [11 Investigate returns](11_investigate_returns.sql). Optional read-only diagnostics on
    concentration, exceptional transactions, and possible reversals. The queries do not verify
    original-sale links or operational causes.

## Manual execution sequence

1. **Stage data with 00.** Highlight and run individual statements in order. `BULK INSERT` uses `FORMAT = 'CSV'`, `FIRSTROW = 2`, and `CODEPAGE = '65001'`. Check the first import and transfer (525,461 rows) before truncating the intermediate helper. Check the second import (541,910 rows) and both worksheet labels in staging. The final staging total is 1,067,371, with two source labels and no null lineage. Confirm the known corruption-pattern count is zero before running the final helper cleanup separately.
2. **Build and validate cleaned data with 01, 02, and 03.** Review the affected rows before deletions. Duplicate identity uses invoice, stock code, description, quantity, invoice date, unit price, customer ID, and country. Excluding the source-sheet label from the duplicate key allows matching copies across sheets to be removed. The `TEST%` rule removes stock codes that start with `TEST`. Validate the recorded reconciliation of 34,335 duplicate copies and 17 test rows removed, leaving 1,033,019 cleaned lines. Use 04 only to explore description stability if needed.
3. **Build and validate the dimensional model with 05, 06, and 07.** Follow the dimension sections in order, including the weekday/weekend correction after loading the date dimension. Check item uniqueness by stock code and dimension row counts before loading the fact. In 06, check fact row counts, key mappings, and values before adding the four foreign keys. In 07, confirm 1,033,019 fact rows, zero null or unmatched foreign keys, and four enabled, trusted foreign keys.
4. **Run the analyses on the validated star schema.** Run 08 to 10 for the three business questions and use 11 for targeted investigations. These scripts are read-only. Review any row-level diagnostic outputs privately.

**Stop after an error or an unexpected check.** Earlier successful statements can persist. The scripts have no automatic rollback, and the development journals contain historical checks and corrections. Inspect the resulting state before deciding how to resume. Re-running create, insert, delete, or alter statements against a populated database can fail, change data, or duplicate rows.

## Business rules and validation evidence

- `is_return` marks C-prefixed invoices. Negative quantities on non-C invoices are stock adjustments. Product analysis excludes those adjustments and non-product line types. Net sales retain signed return amounts.
- Missing customer IDs stay null in cleaned data and map to key `-1` on the fact. Customer segmentation excludes unknown customers and known customers with no qualifying purchase. Missing descriptions are retained.
- The owner executed and reconciled the saved analysis scripts 08 to 11 in SQL Server. Excel Power Query implemented matching calculations separately against the same cleaned source. The comparison reconciled monthly revenue and orders, customer segments, and returns. The workbook stays private. The Power BI validations described in the [report documentation](../power-bi/README.md) are historical project evidence.

## Reproducibility boundaries

The recreated CSVs matched the retained prepared exports by SHA-256. The exact original import command and settings are unknown. The owner executed the individual staging statements represented in Script 00. The consolidated file was reviewed statically and its standalone rerun was waived. The final intermediate-table `DROP` was agreed but was outside the owner's individual runs.

The historic dataset also received a targeted description-encoding correction, documented in the [data reference](../docs/data-reference.md). The shared CSV format and Script 00 checks describe the reconstructed import route. The public scripts do not include a separate repair batch. A fresh end-to-end run of this package and a cross-machine rebuild remain unverified.
