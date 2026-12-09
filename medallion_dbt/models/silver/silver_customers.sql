-- SILVER: clean, typed, one row per customer.
-- Power Query equivalent: Trim, Format > Capitalize, Change Type, Replace Values, Remove Duplicates.

with source as (

    select * from {{ source('bronze', 'customers') }}

),

cleaned as (

    select
        try_to_number(customer_id)                           as customer_id,
        initcap(trim(first_name))                            as first_name,
        initcap(trim(last_name))                             as last_name,
        lower(trim(email))                                   as email,
        initcap(trim(city))                                  as city,
        coalesce(nullif(trim(country), ''), 'Unknown')       as country,
        -- two date formats arrive in the file: 2025-10-09 and 09/03/2026
        coalesce(
            try_to_date(trim(signup_date), 'YYYY-MM-DD'),
            try_to_date(trim(signup_date), 'DD/MM/YYYY')
        )                                                    as signup_date,
        _loaded_at
    from source

)

select * exclude (_loaded_at)
from cleaned
where customer_id is not null
-- keep the most recently loaded row for each customer (removes duplicates)
qualify row_number() over (partition by customer_id order by _loaded_at desc) = 1
