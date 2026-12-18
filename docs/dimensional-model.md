# Dimensional model / Modelo dimensional

Status: current

**EN:** Kimball star schema in the `gold` schema. Two facts with different grain share the dimensions. Medallion layers: **bronze** `raw.booking_events` (as received), **silver** `silver.*` (typed and de-duplicated, one row per event or per booking), **gold** `gold.*` (dimensions, facts and marts for people and dashboards).
**ES:** Esquema en estrella de Kimball en el schema `gold`. Dos hechos de distinto grano comparten las dimensiones. Capas medallion: **bronce** `raw.booking_events` (como llegó), **plata** `silver.*` (tipado y sin duplicados, una fila por evento o por reserva), **oro** `gold.*` (dimensiones, hechos y marts para personas y tableros).

```
                dim_date (date_day)
                    ▲  starts_on, paid_on
dim_location ◀── fact_booking (grain: one booking, current state) ──▶ dim_space
 (location_id)       ▲ booking_id                                    (space_id → location_id)
                     │
              fact_booking_event (grain: one status change; occurred_on → dim_date)

mart_occupancy_by_location_day   = fact_booking ⨝ dim_location, status in (Confirmed, CheckedIn), by UTC start day
mart_revenue_by_location_month   = fact_booking ⨝ dim_location ⨝ dim_date(paid_on), paid bookings only
```

| Table | Grain / Grano | Key | Measures / Medidas |
|---|---|---|---|
| `gold.fact_booking` | one booking, current state / una reserva, estado actual | `booking_id` | `hours_booked`, `net_amount`, `vat_amount`, `total_amount`, `refund_amount`, `net_revenue` |
| `gold.fact_booking_event` | one status change / un cambio de estado | `event_id` | `total_amount`, `refund_amount` |
| `gold.dim_location` | one location / una sede | `location_id` | name / nombre |
| `gold.dim_space` | one space / un espacio | `space_id` | name, type / nombre, tipo |
| `gold.dim_date` | one UTC day / un día UTC | `date_day` | year, month, ISO weekday, weekend |

Decisions / Decisiones: (1) the latest event wins for the booking state (window function `row_number`), `paid_at` is the first `Confirmed` event; (2) revenue counts only bookings that were paid and subtracts the refund of a later cancellation; (3) days and months are UTC (Faro stores UTC; the location time zone is not in the event, see tech debt); (4) amounts keep their own currency, marts group by currency, nothing is converted. / (1) gana el último evento para el estado, `paid_at` es el primer `Confirmed`; (2) los ingresos cuentan solo reservas pagadas y restan el reembolso de una cancelación posterior; (3) días y meses en UTC; (4) los importes conservan su moneda, los marts agrupan por moneda, nada se convierte.

**Lineage / Linaje:** `dbt docs generate && dbt docs serve --project-dir dbt --profiles-dir dbt` inside the container draws the graph from `source('raw','booking_events')` to the marts. / dentro del contenedor dibuja el grafo desde el source hasta los marts.

**Quality / Calidad (UC-196):** `unique` / `not_null` on every key, `relationships` from facts to dimensions, `accepted_values` on status and currency, and singular tests in `dbt/tests`: total = net + VAT, a booking ends after it starts, refund never above total, no negative amount. `./run.ps1 -BreakData` proves they stop the pipeline. / `unique` y `not_null` en cada clave, `relationships` de hechos a dimensiones, `accepted_values` en estado y moneda, y tests singulares en `dbt/tests`.
