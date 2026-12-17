# Power BI report guide

The three pages of [Online Retail Analytics](../README.md) support a business review of merchandise sales, purchase frequency, and flagged returns. The previews show the report with its slicers cleared. The interactive PBIX and the Excel cross-validation workbook remain private. This repository provides static previews and [selected DAX definitions](dax-measures.md).

## Report pages

### Sales Performance

[Sales Performance preview](images/sales-performance.png)

- **Business use and visuals.** Follow Net Product Sales, Sales Orders, and Net Sales per Order.
  Monthly charts compare sales and orders, with January to November totals and a monthly sales
  year-over-year chart.
- **Filters and periods.** With slicers clear, the cards use the full observed history. Country scopes
  the cards and charts. Analysis Period scopes the cards. The five charts keep their fixed comparison
  windows and exclude December.

### Customer Behavior

[Customer Behavior preview](images/customer-behavior.png)

- **Business use and visuals.** Compare Identified Purchasing Customers and Segmented Customer Sales
  After Returns. Bars show purchaser counts, net spending, and spending shares. A table explains the
  frequency bands. The share card defaults to High repeat and can respond to a segment selection.
- **Filters and periods.** Country and Analysis Period scope the metrics. Historical segment
  membership stays fixed. In the accepted report, selecting a segment in the count chart scopes the
  cards and highlights the linked sales charts.

### Returns & Cancellations

[Returns & Cancellations preview](images/returns-cancellations.png)

- **Business use and visuals.** Review signed amount, line and document counts, and three rates.
  Monthly charts show returns as a positive magnitude and show the return-value rate. A table compares
  current and prior values.
- **Filters and periods.** With slicers clear, the cards use the full observed history. The monthly
  charts show January to November series and respond to Country. Analysis Period applies to the cards
  and comparison table. The table defaults to January to November 2011 versus January to November
  2010.

The shared navigator follows the page order shown above. Country and Analysis Period are synchronized across pages, with Analysis Period using the calendar year/month hierarchy. Labels and notes distinguish fixed chart periods from filtered cards. In the returns comparison, a direct date filter sets the current selection. The prior range shifts the selected start and end back 12 months. Prior results require a contiguous selection and complete prior coverage. Selecting December 2011 in the Analysis Period hierarchy uses December 1–9, 2011, the observed portion of that month, and compares it with December 1–9, 2010. Changes in rate rows are percentage-point differences.

## Metric definitions

Qualifying lines are products with stock adjustments excluded. Values are in GBP. Measures follow the selected filter context unless a visual or formula supplies a period override.

| Measure | Definition |
| --- | --- |
| Net Product Sales | Sum of signed qualifying product amounts, including flagged return amounts. |
| Sales Orders | Count of distinct qualifying non-return invoices. |
| Net Sales per Order | Net Product Sales divided by Sales Orders. Returns-adjusted sales are in the numerator. |
| Identified Purchasing Customers | Distinct identified customer keys with a qualifying non-return purchase in the selected context. |
| Segmented Customer Sales After Returns | Signed net product sales for identified customers with a historical purchasing band. |
| Return Amount (Signed) | Sum of signed flagged amounts on qualifying product lines. |
| Return/Cancellation Lines | Count of flagged qualifying product rows. |
| Return/Cancellation Invoices | Count of distinct flagged qualifying product invoices. |
| Return Amount (% of Sales Before Returns) | Absolute aggregate signed return amount divided by qualifying non-return product sales. |
| Return Invoices (% of Qualifying Invoices) | Flagged qualifying invoices divided by qualifying sales orders plus flagged invoice count. |
| Return Lines (% of Product Lines) | Flagged qualifying product rows divided by all qualifying product rows. |

The segments are **One-time** (1 order), **Low repeat** (2 to 3), **Moderate repeat** (4 to 10), and **High repeat** (11 or more). Unknown customers and customers without a qualifying purchase have no band. The segment share uses net spending by eligible segmented customers as its denominator. The return-document share describes the mix of qualifying documents. Identifying the share of original purchases returned would require verified links to those purchases. A return flag can include an administrative reversal. See the [data interpretation limits](../docs/data-reference.md#interpretation-limits).

## Semantic model and refresh

- **Model relationships.** The imported SQL fact table has one row per invoice line. Four active one-to-many relationships filter from the date, customer, item, and country dimensions to the fact. The marked date is `dim_date[full_date]`, and the fact joins to the SQL date dimension by `date_key`. The [star schema](images/star-schema.png) depicts the physical SQL model.
- **Calculations.** The accepted model had 48 visible DAX measures, three dynamic numeric format expressions, and three user-created customer calculated columns. Two disconnected tables supply segment labels and return metric choices. The [DAX reference](dax-measures.md) shows a curated subset of the accepted expressions.
- **Refresh prerequisites.** The private Power BI Desktop report uses Import mode. Five SQL Server queries read the populated `dbo.fact_invoice_line` and four dimensions after the [SQL build and validation](../sql/README.md). On a compatible setup, refresh requires pointing Power BI to the intended SQL Server instance and database and providing credentials with read access to those tables. Updates to SQL become visible in the import after refresh.
- **Validation boundary.** The owner previously completed a Desktop refresh and checked the imported counts, KPIs, navigation, slicers, and representative interactions in the accepted project. The documentation uses that historical evidence. A fresh refresh and a cross-machine rebuild are outside this verification.
