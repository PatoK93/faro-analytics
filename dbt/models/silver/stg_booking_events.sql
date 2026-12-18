-- Silver: one typed row per event. Parsing the JSON happens here and nowhere else. / Plata: una fila tipada por evento. El JSON se lee acá y en ningún otro lado.
select
    message_id as event_id,
    (payload ->> 'bookingId')::uuid as booking_id,
    (payload ->> 'tenantId')::uuid as tenant_id,
    (payload ->> 'memberId')::uuid as member_id,
    (payload ->> 'locationId')::uuid as location_id,
    payload ->> 'locationName' as location_name,
    (payload ->> 'spaceId')::uuid as space_id,
    payload ->> 'spaceName' as space_name,
    payload ->> 'spaceType' as space_type,
    payload ->> 'status' as status,
    (payload ->> 'startsAt')::timestamptz as starts_at,
    (payload ->> 'endsAt')::timestamptz as ends_at,
    (payload ->> 'attendees')::integer as attendees,
    (payload ->> 'net')::numeric(14, 2) as net_amount,
    (payload ->> 'vat')::numeric(14, 2) as vat_amount,
    (payload ->> 'total')::numeric(14, 2) as total_amount,
    upper(payload ->> 'currency') as currency,
    (payload ->> 'refundAmount')::numeric(14, 2) as refund_amount,
    (payload ->> 'occurredAt')::timestamptz as occurred_at,
    loaded_at
from {{ source('raw', 'booking_events') }}
where type = 'BookingStatusChanged' and version = 1
