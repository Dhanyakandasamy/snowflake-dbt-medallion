-- GOLD: DATE dimension (2025-01-01 to 2027-12-31).
-- Same idea as CALENDAR() / a date table marked as "Date table" in Power BI.

with spine as (

    select
        dateadd(day, row_number() over (order by seq4()) - 1, '2025-01-01'::date) as date_day
    from table(generator(rowcount => 1095))   -- 3 years of days

)

select
    date_day,
    year(date_day)                                       as year,
    quarter(date_day)                                    as quarter,
    'Q' || quarter(date_day)                             as quarter_name,
    month(date_day)                                      as month,
    monthname(date_day)                                  as month_short_name,
    to_char(date_day, 'YYYY-MM')                         as year_month,
    day(date_day)                                        as day_of_month,
    dayname(date_day)                                    as day_short_name,
    dayofweekiso(date_day)                               as day_of_week,      -- 1 = Monday
    dayofweekiso(date_day) in (6, 7)                     as is_weekend
from spine
