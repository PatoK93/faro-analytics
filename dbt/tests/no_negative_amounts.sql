-- UC-196: no amount is negative. / Ningún importe es negativo.
select event_id
from {{ ref('stg_booking_events') }}
where net_amount < 0 or vat_amount < 0 or total_amount < 0 or refund_amount < 0
