-- GOLD: customer DIMENSION, enriched with purchase behaviour.
-- Calculated once here instead of as DAX measures, so every report gets the same answer.

with customers as (

    select * from {{ ref('silver_customers') }}

),

customer_sales as (

    select
        customer_id,
        min(order_date)                                  as first_order_date,
        max(order_date)                                  as last_order_date,
        count(distinct iff(not is_cancelled, order_id, null)) as total_orders,
        sum(net_revenue)                                 as lifetime_revenue
    from {{ ref('fct_sales') }}
    group by customer_id

)

select
    customers.customer_id,
    customers.first_name,
    customers.last_name,
    customers.first_name || ' ' || customers.last_name   as full_name,
    customers.email,
    customers.city,
    customers.country,
    customers.signup_date,
    customer_sales.first_order_date,
    customer_sales.last_order_date,
    coalesce(customer_sales.total_orders, 0)             as total_orders,
    coalesce(customer_sales.lifetime_revenue, 0)         as lifetime_revenue,
    case
        when coalesce(customer_sales.lifetime_revenue, 0) >= 60000 then 'High value'
        when coalesce(customer_sales.lifetime_revenue, 0) >= 30000 then 'Medium value'
        when coalesce(customer_sales.lifetime_revenue, 0) >  0     then 'Low value'
        else 'No purchases'
    end                                                  as customer_segment
from customers
left join customer_sales
    on customers.customer_id = customer_sales.customer_id
