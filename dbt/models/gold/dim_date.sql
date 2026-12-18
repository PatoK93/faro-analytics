-- Gold, dimension: one row per calendar day (UTC) between the first and the last booking date, with a month of margin. / Oro, dimensión: una fila por día calendario (UTC) entre la primera y la última fecha de reserva, con un mes de margen.
with bounds as (
    select
        coalesce(min(starts_at)::date, current_date) - 31 as first_day,
        coalesce(max(starts_at)::date, current_date) + 31 as last_day
    from {{ ref('stg_booking_events') }}
)

select
    day::date as date_day,
    extract(year from day)::integer as year,
    extract(month from day)::integer as month,
    date_trunc('month', day)::date as month_start,
    to_char(day, 'YYYY-MM') as year_month,
    extract(isodow from day)::integer as iso_day_of_week,
    extract(isodow from day) in (6, 7) as is_weekend
from bounds, generate_series(first_day, last_day, interval '1 day') as day
