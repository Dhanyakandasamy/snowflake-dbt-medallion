-- SILVER: one row per order, ALWAYS the latest version of that order.
--
-- INCREMENTAL model (like Incremental Refresh in Power BI):
--   * first run         -> processes every bronze row and creates the table
--   * every later run   -> processes only rows loaded AFTER the last run,
--                          then MERGEs them in on order_id (insert new, update changed)
--   * --full-refresh    -> throws the table away and rebuilds from scratch

{{
    config(
        materialized         = 'incremental',
        unique_key           = 'order_id',
        incremental_strategy = 'merge'
    )
}}

with source as (

    select * from {{ source('bronze', 'orders') }}

    {% if is_incremental() %}
    -- {{ this }} = this model's own table. Only pick up rows newer than what we already have.
    where _loaded_at > (select max(_loaded_at) from {{ this }})
    {% endif %}

),

cleaned as (

    select
        try_to_number(order_id)                              as order_id,
        try_to_number(customer_id)                           as customer_id,
        try_to_date(order_date)                              as order_date,
        case lower(trim(status))
            when 'canceled' then 'cancelled'
            else lower(trim(status))
        end                                                  as order_status,   -- 'Shipped ' / 'COMPLETED' -> shipped / completed
        try_to_timestamp_ntz(updated_at)                     as updated_at,
        _loaded_at
    from source

)

select *
from cleaned
where order_id is not null
-- if the same order arrives more than once in a batch, keep the newest
qualify row_number() over (partition by order_id order by updated_at desc, _loaded_at desc) = 1
