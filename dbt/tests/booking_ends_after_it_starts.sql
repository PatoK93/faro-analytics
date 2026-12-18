-- UC-196: a booking ends after it starts. / Una reserva termina después de empezar.
select
    event_id,
    starts_at,
    ends_at
from {{ ref('stg_booking_events') }}
where ends_at <= starts_at
