-- Mart (UC-195): hours booked per location and day. A booking occupies the space when it is Confirmed or CheckedIn (the day is the UTC start day).
-- Mart (UC-195): horas reservadas por sede y día. Una reserva ocupa el espacio si está Confirmada o con Check-in (el día es el de inicio en UTC).
select
    fact.starts_on as date_day,
    location.location_id,
    location.location_name,
    count(*) as bookings,
    sum(fact.hours_booked) as hours_booked,
    count(distinct fact.space_id) as spaces_used
from {{ ref('fact_booking') }} as fact
inner join {{ ref('dim_location') }} as location on fact.location_id = location.location_id
where fact.status in ('Confirmed', 'CheckedIn')
group by fact.starts_on, location.location_id, location.location_name
