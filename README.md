# Online Retail Analytics

An independent retail analytics portfolio project using historical transactions from a UK-based online retailer. I used SQL Server to prepare and model the data, Excel Power Query to cross-check calculations, and Power BI to present the results in a three-page report.

## Key findings

- **Sales performance.** Across the full observed period, net product sales were **£18,927,399.05**,
  with **41,358 qualifying sales orders**. In January to November 2011 versus the same months in 2010,
  net product sales rose **2.33%**, orders fell **4.84%**, and net sales per order rose **7.54%**.
  Higher net sales per order more than offset the drop in order count. November had the highest net
  product sales in both comparison windows.
  Compare unique purchasers, order frequency, product mix, prices, and quantities per order to
  investigate why order counts fell and order value rose.

- **Customer behavior.** Of **5,853** eligible identified purchasers, **864** were in the
  **High repeat** segment (11+ qualifying orders), or **14.76%** of the group. They accounted for
  **65.57%** (£10,727,962.86) of **£16,359,998.82** in net spending by the eligible customer segments.
  This concentration poses a potential revenue risk because a decline in High repeat purchasing could
  disproportionately affect net product sales within the eligible segments.
  Investigate retention and repeat-purchase opportunities for High repeat and other eligible segments
  by comparing recency, order frequency, order value, and product preferences.

- **Returns and cancellations.** Flagged product returns and cancellations totaled **−£716,462.57**,
  across **17,915 lines** and **7,406 invoices**. The absolute signed amount was **3.65%** of product
  sales before returns. Flagged invoices represented **15.19%** of qualifying invoice documents, and
  flagged lines represented **1.75%** of qualifying product lines.
  Examine patterns by product, country, and period. Request return-reason and operational records
  before attributing causes or assessing performance against a target.

Qualifying product measures exclude stock adjustments and other line types. Net product sales include signed flagged amounts. A qualifying sales order is a distinct invoice with an eligible non-return product line. The return-document share divides flagged invoices by qualifying sales orders plus flagged invoices. The line share divides flagged product lines by all qualifying product lines. See the [metric definitions](power-bi/README.md#metric-definitions).

## Business questions

1. How do revenue and order activity change over time, and what seasonal patterns are present?
2. How do customers differ in value and repeat-purchase behavior?
3. What impact do returns and cancellations have on sales performance?

## Data and workflow

The source is [Online Retail II](https://archive.ics.uci.edu/dataset/502/online%2Bretail%2Bii), covering 1 December 2009 to 9 December 2011. I prepared two worksheet CSV exports. SQL Server holds the staging, cleaned, and dimensional layers. I ran the SQL through SQL Server Management Studio (SSMS). The staging-to-cleaned process reconciled **1,067,371 rows to 1,033,019**, which became one fact row per cleaned invoice line.

I implemented the comparison calculations separately in SQL and Excel Power Query against the **same cleaned source** and reconciled monthly sales and orders, customer segments, and returns. Power BI uses an imported semantic model with related fact and dimension tables, reusable DAX measures, and page-specific filters. The public deliverables are the SQL scripts, documentation, and static previews.

## Report previews

**Sales Performance** compares monthly net product sales and qualifying orders across matched January to November windows.

![Sales Performance report showing revenue and order KPIs, monthly comparisons, and sales changes against the prior year](power-bi/images/sales-performance.png)

**Customer Behavior** shows purchaser counts and net sales across four historical frequency segments.

![Customer Behavior report showing purchaser counts, net sales, and sales concentration by purchase-frequency segment](power-bi/images/customer-behavior.png)

**Returns & Cancellations** shows signed amounts, activity counts, rate metrics, and a current-versus-prior comparison.

![Returns and Cancellations report showing six return metrics, monthly charts, and a comparison table](power-bi/images/returns-cancellations.png)

**SQL star schema** connects invoice-line facts to date, customer, item, and country dimensions.

![SQL star schema showing one invoice-line fact table and four dimensions connected by their keys](power-bi/images/star-schema.png)

## Limitations

- December 2009 is the only observed month in 2009, and December 2011 ends on the 9th. The year-over-year findings use matched January to November periods. The coverage supports comparisons within these observations and limits conclusions about longer-term seasonality.
- The dataset supports revenue analysis. Profit requires reliable cost and expense data.
- Customer segmentation excludes unidentified purchasers. Recorded purchase frequency describes the observed period and cannot establish loyalty, retention, or churn.
- A flagged invoice can reflect an administrative reversal. The source does not verify physical returns, completed refunds, return reasons, or links to original sales. Evaluating the 3.65% rate requires a suitable baseline or benchmark.

## Project documentation

- [SQL workflow and manual execution guide](sql/README.md)
- [Power BI report and metric definitions](power-bi/README.md)
- [Selected DAX measures and dependencies](power-bi/dax-measures.md)
- [Data lineage and field reference](docs/data-reference.md)

## Attribution and license

Chen, D. (2012). *Online Retail II* [Dataset]. UCI Machine Learning Repository. [DOI 10.24432/C5CG6D](https://doi.org/10.24432/C5CG6D). The dataset is licensed under CC BY 4.0 and is excluded from this repository. The [MIT License](LICENSE) applies to original code and technical documentation where rights permit. The raw and prepared data, Excel workbook, and Power BI file remain private.
