-- Gold, dimension: one row per location, with its latest name. / Oro, dimensión: una fila por sede, con su último nombre.
select distinct on (location_id)
    location_id,
    tenant_id,
    location_name
from {{ ref('stg_booking_events') }}
order by location_id asc, occurred_at desc
