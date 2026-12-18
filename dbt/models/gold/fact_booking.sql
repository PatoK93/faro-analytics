-- Gold, fact. Grain: one booking, in its current state. Measures: hours booked, net, VAT, total, refund and net revenue (only bookings that were paid count).
-- Oro, hecho. Grano: una reserva, en su estado actual. Medidas: horas reservadas, neto, IVA, total, reembolso e ingreso neto (solo cuentan las reservas que se pagaron).
select
    booking_id,
    tenant_id,
    member_id,
    location_id,
    space_id,
    starts_at::date as starts_on,
    paid_at::date as paid_on,
    status,
    was_paid,
    attendees,
    round(extract(epoch from (ends_at - starts_at)) / 3600.0, 2) as hours_booked,
    net_amount,
    vat_amount,
    total_amount,
    refund_amount,
    case when was_paid then total_amount - refund_amount else 0 end as net_revenue,
    currency
from {{ ref('int_booking_state') }}
