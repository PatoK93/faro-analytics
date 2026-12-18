-- Silver: one row per booking, rebuilt from its events (window functions): the latest status, when it was paid and what was refunded.
-- Plata: una fila por reserva, reconstruida desde sus eventos (funciones de ventana): el último estado, cuándo se pagó y cuánto se reembolsó.
with ranked as (
    select
        *,
        row_number() over (partition by booking_id order by occurred_at desc, loaded_at desc, event_id desc) as recency
    from {{ ref('stg_booking_events') }}
),

paid as (
    select
        booking_id,
        min(occurred_at) as paid_at
    from {{ ref('stg_booking_events') }}
    where status = 'Confirmed'
    group by booking_id
)

select
    ranked.booking_id,
    ranked.tenant_id,
    ranked.member_id,
    ranked.location_id,
    ranked.location_name,
    ranked.space_id,
    ranked.space_name,
    ranked.space_type,
    ranked.status,
    ranked.starts_at,
    ranked.ends_at,
    ranked.attendees,
    ranked.net_amount,
    ranked.vat_amount,
    ranked.total_amount,
    ranked.currency,
    ranked.refund_amount,
    ranked.occurred_at as last_event_at,
    paid.paid_at,
    paid.paid_at is not null as was_paid
from ranked
left join paid on ranked.booking_id = paid.booking_id
where ranked.recency = 1
