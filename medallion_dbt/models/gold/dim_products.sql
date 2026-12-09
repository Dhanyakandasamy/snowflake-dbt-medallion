-- GOLD: product DIMENSION.

select
    product_id,
    product_name,
    category,
    unit_price                                           as list_price,
    is_active,
    case
        when unit_price >= 3000 then 'Premium'
        when unit_price >= 1000 then 'Mid-range'
        else 'Budget'
    end                                                  as price_band
from {{ ref('silver_products') }}
