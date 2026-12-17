# Selected Power BI DAX measures

Representative expressions from the accepted [Power BI report](README.md). This reference includes 12 of the 48 visible measures and three supporting customer calculated columns. It focuses on the calculations needed to interpret the previews. Presentation-only labels and dynamic formats for the return comparison table are outside this selection.

The measures use the SQL fact and dimension relationships in the [data reference](../docs/data-reference.md). Item filters flow through the item dimension. Report slicers and period settings determine the filter context.

## Sales and comparable periods

### Net Product Sales

Sums signed GBP line amounts where the line type is product and the stock-adjustment flag is false. It includes signed return amounts in the active filter context.

```dax
Net Product Sales =
CALCULATE(
    SUM(fact_invoice_line[line_amount]), 
    dim_item[line_item_type] = "product" , 
    fact_invoice_line[is_stock_adjustment] = FALSE
)
```

### Sales Orders

Counts distinct qualifying non-return invoice identifiers in the active context. Multiple invoice lines can contribute to one order.

```dax
Sales Orders =
CALCULATE(
    DISTINCTCOUNT(fact_invoice_line[invoice]),
    dim_item[line_item_type] = "product",
    fact_invoice_line[is_stock_adjustment] = FALSE(),
    fact_invoice_line[is_return] = FALSE()
)
```

### Net Sales per Order

Divides returns-adjusted Net Product Sales by Sales Orders. The result is GBP per qualifying order. A zero or blank order denominator yields blank.

```dax
Net Sales per Order =
CALCULATE(
    DIVIDE([Net Product Sales], [Sales Orders])
)
```

### Net Product Sales (Last Year)

Evaluates Net Product Sales under the corresponding prior-year date context from the marked date table. The year-over-year chart applies its own non-December scope.

```dax
Net Product Sales (Last Year) =
CALCULATE(
    [Net Product Sales],
    SAMEPERIODLASTYEAR(dim_date[full_date])
)
```

### Net Product Sales YoY Change %

Divides the difference between current and prior-year net sales by prior-year net sales. A zero or missing prior denominator yields blank.

```dax
Net Product Sales YoY Change % =
VAR current_sales = [Net Product Sales]
VAR previous_sales = [Net Product Sales (Last Year)]
RETURN
    DIVIDE(current_sales - previous_sales, previous_sales)
```

## Identified customers and concentration

### Identified Purchasing Customers

Counts distinct known customer keys with qualifying non-return product activity in the active context.

```dax
Identified Purchasing Customers =
CALCULATE(
    DISTINCTCOUNT(fact_invoice_line[customer_key]),
    dim_item[line_item_type] = "product",
    fact_invoice_line[is_stock_adjustment] = FALSE(),
    fact_invoice_line[is_return] = FALSE(),
    fact_invoice_line[customer_key] <> -1
)
```

### Segmented Customer Sales After Returns

Reuses Net Product Sales for known, historically segmented customers. KEEPFILTERS intersects the eligibility condition with the active segment filter. Signed returns remain in the GBP total.

```dax
Segmented Customer Sales After Returns =
CALCULATE(
    [Net Product Sales],
    fact_invoice_line[customer_key] <> -1,
    KEEPFILTERS(
        dim_customer[historical_frequency_segment] <> BLANK()
    )
) 
```

### Selected or Default Segment Sales After Returns

Uses Segmented Customer Sales After Returns for the directly filtered segments. With no direct segment filter it uses High repeat. Country and date context still apply.

```dax
Selected or Default Segment Sales After Returns =
IF(
    ISFILTERED(dim_customer[historical_frequency_segment]),
    [Segmented Customer Sales After Returns],
    CALCULATE(
        [Segmented Customer Sales After Returns],
        dim_customer[historical_frequency_segment] = "High repeat"
    )
)
```

### Customer Segment Sales % of Segmented Sales

Divides the selected or default segment's signed spending by all eligible segmented spending. The denominator clears the segment and its sort-column filters, retaining other context, including country and date. DIVIDE yields blank for a zero or blank denominator.

```dax
Customer Segment Sales % of Segmented Sales =
VAR numerator = [Selected or Default Segment Sales After Returns]
VAR denominator =
    CALCULATE(
        [Segmented Customer Sales After Returns],
        REMOVEFILTERS(dim_customer[historical_frequency_segment]),
        REMOVEFILTERS(dim_customer[historical_frequency_segment_sort])
    )
RETURN
    DIVIDE(numerator, denominator)
```

## Returns and cancellations

### Return Amount (Signed)

Sums signed flagged amounts on qualifying product lines in GBP. Returns zero when qualifying product activity exists without flagged amounts, and blank when there is no qualifying product activity.

```dax
Return Amount (Signed) =
VAR return_amount =
    CALCULATE(
        SUM(fact_invoice_line[line_amount]),
        dim_item[line_item_type] = "product",
        fact_invoice_line[is_return] = TRUE(),
        fact_invoice_line[is_stock_adjustment] = FALSE()
    )
VAR product_lines =
    CALCULATE(
        COUNTROWS(fact_invoice_line),
        dim_item[line_item_type] = "product",
        fact_invoice_line[is_stock_adjustment] = FALSE()
    )
RETURN
    IF(
        product_lines > 0,
        COALESCE(return_amount, 0),
        BLANK()
    )
```

### Product Sales Before Returns

Sums qualifying non-return product line amounts in GBP. This is the value-rate denominator in the active context.

```dax
Product Sales Before Returns =
CALCULATE(
    SUM(fact_invoice_line[line_amount]),
    dim_item[line_item_type] = "product",
    fact_invoice_line[is_return] = FALSE(),
    fact_invoice_line[is_stock_adjustment] = FALSE()
)
```

### Return Amount (% of Sales Before Returns)

Divides the absolute value of the aggregate signed return amount by Product Sales Before Returns. The absolute value applies after aggregation. A zero or missing denominator yields blank.

```dax
Return Amount (% of Sales Before Returns) =
VAR return_value = ABS([Return Amount (Signed)])
VAR nonreturn_sales = [Product Sales Before Returns]
RETURN
    DIVIDE(return_value,nonreturn_sales)
```

## Calculated columns used by the customer measures

These columns are on `dim_customer`. They establish a historical band and sort order for each customer. Report filters change the evaluated measures while the stored segments stay fixed.

### lifetime_sales_orders

Counts qualifying orders for each customer using Sales Orders. The calculated column is evaluated across the available history when the model is calculated.

```dax
lifetime_sales_orders =
COALESCE([Sales Orders], 0)
```

### historical_frequency_segment

Assigns the four reported bands. Unknown Customer and zero-order customers have a blank band.

```dax
historical_frequency_segment =
SWITCH(
    TRUE(),
    dim_customer[customer_key] = -1, BLANK(),
    dim_customer[lifetime_sales_orders] = 0, BLANK(),
    dim_customer[lifetime_sales_orders] = 1, "One-time",
    dim_customer[lifetime_sales_orders] >= 2 && dim_customer[lifetime_sales_orders] <= 3, "Low repeat",
    dim_customer[lifetime_sales_orders] >= 4 && dim_customer[lifetime_sales_orders] <= 10, "Moderate repeat",
    dim_customer[lifetime_sales_orders] >= 11, "High repeat"
)
```

### historical_frequency_segment_sort

Provides the numeric order for the segment labels. The share measure clears this sort-column filter along with the segment filter.

```dax
historical_frequency_segment_sort =
SWITCH(
    TRUE(),
    dim_customer[customer_key] = -1, BLANK(),
    dim_customer[lifetime_sales_orders] = 0, BLANK(),
    dim_customer[lifetime_sales_orders] = 1, 1,
    dim_customer[lifetime_sales_orders] >= 2 && dim_customer[lifetime_sales_orders] <= 3, 2,
    dim_customer[lifetime_sales_orders] >= 4 && dim_customer[lifetime_sales_orders] <= 10, 3,
    dim_customer[lifetime_sales_orders] >= 11, 4
)
```
