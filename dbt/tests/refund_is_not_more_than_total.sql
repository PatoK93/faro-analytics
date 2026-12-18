-- UC-196: nobody is refunded more than they paid, and nothing is refunded on a booking that was never paid. / Nadie recibe más de lo que pagó, ni se reembolsa una reserva que nunca se pagó.
select
    booking_id,
    total_amount,
    refund_amount,
    was_paid
from {{ ref('int_booking_state') }}
where refund_amount > total_amount or refund_amount < 0 or (not was_paid and refund_amount > 0)
