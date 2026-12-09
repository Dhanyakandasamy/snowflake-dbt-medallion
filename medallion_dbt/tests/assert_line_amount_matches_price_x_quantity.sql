-- A "singular" test: a query that should return ZERO rows.
-- If any row comes back, dbt marks the test as failed and shows you how many.

select
    order_item_id,
    quantity,
    unit_price,
    line_amount
from {{ ref('fct_sales') }}
where line_amount <> quantity * unit_price
   or quantity <= 0
   or net_revenue < 0
