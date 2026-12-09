-- SILVER: valid order lines only.

with source as (

    select * from {{ source('bronze', 'order_items') }}

),

cleaned as (

    select
        try_to_number(order_item_id)                         as order_item_id,
        try_to_number(order_id)                              as order_id,
        try_to_number(product_id)                            as product_id,
        try_to_number(quantity)                              as quantity,
        try_to_number(replace(unit_price, ',', ''), 10, 2)   as unit_price,
        _loaded_at
    from source

)

select
    order_item_id,
    order_id,
    product_id,
    quantity,
    unit_price,
    quantity * unit_price                                    as line_amount
from cleaned
where order_item_id is not null
  and quantity > 0                                           -- drop the bad line with quantity 0
qualify row_number() over (partition by order_item_id order by _loaded_at desc) = 1
