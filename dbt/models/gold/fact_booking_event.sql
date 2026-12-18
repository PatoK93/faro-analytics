-- Gold, fact. Grain: one status change of a booking. Lets you ask how long bookings take to be paid, how many are cancelled after paying, and so on.
-- Oro, hecho. Grano: un cambio de estado de una reserva. Permite preguntar cuánto tarda en pagarse una reserva, cuántas se cancelan después de pagar, etc.
select
    event_id,
    booking_id,
    location_id,
    space_id,
    occurred_at::date as occurred_on,
    occurred_at,
    status,
    total_amount,
    refund_amount,
    currency
from {{ ref('stg_booking_events') }}
