-- SILVER: clean product list.

with source as (

    select * from {{ source('bronze', 'products') }}

)

select
    try_to_number(product_id)                                as product_id,
    trim(product_name)                                       as product_name,
    initcap(trim(category))                                  as category,      -- 'electronics ' -> 'Electronics'
    try_to_number(replace(unit_price, ',', ''), 10, 2)       as unit_price,    -- '2,499.00' -> 2499.00
    coalesce(try_to_boolean(trim(is_active)), false)         as is_active      -- Y / yes / true / 1 -> TRUE
from source
where try_to_number(product_id) is not null
qualify row_number() over (partition by product_id order by _loaded_at desc) = 1
