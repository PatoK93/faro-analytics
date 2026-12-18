-- Gold, dimension: one row per space. / Oro, dimensión: una fila por espacio.
select distinct on (space_id)
    space_id,
    tenant_id,
    location_id,
    space_name,
    space_type
from {{ ref('stg_booking_events') }}
order by space_id asc, occurred_at desc
