-- GOLD: the FACT table. Grain = one row per order line.
-- In Power BI this is the table your measures (SUM of revenue, COUNT of orders) run on.

with items as (

    select * from {{ ref('silver_order_items') }}

),

orders as (

    select * from {{ ref('silver_orders') }}

)

select
    items.order_item_id,
    items.order_id,
    orders.customer_id,                                   -- -> dim_customers
    items.product_id,                                     -- -> dim_products
    orders.order_date,                                    -- -> dim_date
    orders.order_status,
    orders.order_status = 'cancelled'                     as is_cancelled,
    items.quantity,
    items.unit_price,
    items.line_amount,
    iff(orders.order_status = 'cancelled', 0, items.line_amount) as net_revenue,
    orders.updated_at                                     as order_updated_at
from items
inner join orders
    on items.order_id = orders.order_id
