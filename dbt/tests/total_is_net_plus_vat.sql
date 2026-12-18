-- UC-196: the total of a booking is its net plus its VAT (one cent of rounding allowed). Rows returned = rows that break the rule.
-- UC-196: el total de una reserva es su neto más su IVA (se tolera un centavo de redondeo). Las filas devueltas son las que rompen la regla.
select
    event_id,
    net_amount,
    vat_amount,
    total_amount
from {{ ref('stg_booking_events') }}
where abs(total_amount - (net_amount + vat_amount)) > 0.01
