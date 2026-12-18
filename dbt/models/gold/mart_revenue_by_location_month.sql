-- Mart (UC-195): revenue per location, month of payment and currency. Only bookings that were paid; the refund of a cancellation is subtracted.
-- Mart (UC-195): ingresos por sede, mes de pago y moneda. Solo reservas que se pagaron; el reembolso de una cancelación se resta.
select
    date.month_start,
    date.year_month,
    location.location_id,
    location.location_name,
    fact.currency,
    count(*) as paid_bookings,
    sum(fact.net_amount) as net_amount,
    sum(fact.vat_amount) as vat_amount,
    sum(fact.total_amount) as total_amount,
    sum(fact.refund_amount) as refunded_amount,
    sum(fact.net_revenue) as net_revenue
from {{ ref('fact_booking') }} as fact
inner join {{ ref('dim_location') }} as location on fact.location_id = location.location_id
inner join {{ ref('dim_date') }} as date on fact.paid_on = date.date_day
where fact.was_paid
group by date.month_start, date.year_month, location.location_id, location.location_name, fact.currency
