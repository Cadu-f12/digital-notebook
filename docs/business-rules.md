# Business Rules

See DM-04 and ID-03 through ID-09 for the complete sales and calculation requirements. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)

## Sales

- Attribute each new sale to the employee linked to the authorized session. Record the time of entry, including offline and while viewing an earlier date. The product name is free text. The gross amount is the total received for all units on the sale.
- Authorized employees share the same ledger permissions. When correcting a date, preserve the sale ID, original employee, and local time of day in `America/Sao_Paulo`. Count the sale once on its corrected date and recalculate totals for both affected days.
- For an exchange, retain the original sale. If the store receives additional money, record that amount as a new sale. Inventory, product catalogs, cash refunds, and imports from the handwritten ledger are outside the MVP scope.

## Reports, commission, and daily pay

- Aggregate gross sales by day, month, or year, applying the selected employee filter and grouping by payment method and employee. Use inclusive start and exclusive end bounds in `America/Sao_Paulo`. Include inactive employees with historical sales in the selectors.
- For commission, filter sales by employee and selected dates, then group them by payment method. Calculate each group's commission as `round(groupGrossAmount * commissionRate / 10000)` and sum the rounded results. Use the current rate for each method, including disabled methods referenced by historical sales. Flag the result as incomplete when a required rate is missing.
- For net sales, use the same filtered groups as the gross report. Calculate the fee in cents as `round(groupGrossAmount * operationFeeRate / 10000)` and subtract it from the group's gross amount. Apply the current rate only to the report calculation. Treat a missing reference or invalid rate as incomplete configuration.
- Sum one manually entered daily pay amount per selected date, including dates with zero sales. Accept zero and reject negative or invalid amounts. Total payable equals daily pay plus commission. Keep these inputs and results in memory for the calculation.
- Flag cached or pending totals as **Parciais** and distinguish unavailable cached periods from confirmed periods with zero sales. Label a payable with incomplete inputs or data **Total parcial**.
