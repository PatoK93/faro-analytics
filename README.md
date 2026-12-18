# faro-analytics

Status: current

**EN:** Analytics for Faro (step 24 of the roadmap, Faro v0.24). Faro publishes one `BookingStatusChanged` event for every booking status change on the `analytics.events` queue (through its transactional outbox). This project loads those events into a PostgreSQL warehouse with an Airflow DAG, turns them into a dimensional model with dbt (bronze, silver, gold), tests the data quality on every run and shows occupancy and revenue per location in Metabase. Synthetic data only; everything is free and local; Python lives only in containers.

**ES:** Analytics de Faro (paso 24 del roadmap, Faro v0.24). Faro publica un evento `BookingStatusChanged` por cada cambio de estado de una reserva en la cola `analytics.events` (por su outbox transaccional). Este proyecto carga esos eventos en un almacén PostgreSQL con un DAG de Airflow, los convierte en un modelo dimensional con dbt (bronce, plata, oro), prueba la calidad de los datos en cada corrida y muestra ocupación e ingresos por sede en Metabase. Solo datos sintéticos; todo gratis y local; Python vive solo en contenedores.

```
Faro API ──outbox──▶ analytics.events (Service Bus) ──▶ Airflow: drain_queue ──▶ raw.booking_events   (bronze)
                                                                    │
                                                         dbt build  ▼
                                      silver: stg_booking_events, int_booking_state
                                      gold:   dim_location, dim_space, dim_date, fact_booking, fact_booking_event,
                                              mart_occupancy_by_location_day, mart_revenue_by_location_month ──▶ Metabase
```

## One command / Un solo comando

```powershell
./run.ps1              # sample events (fixtures/events.jsonl), no Faro needed / eventos de ejemplo, sin Faro
./run.ps1 -WithFaro    # starts Faro's stack in ../Faro, makes real bookings and reads Faro's queue / levanta el stack de Faro, crea reservas reales y lee su cola
./run.ps1 -BreakData   # also breaks a value on purpose: dbt build must fail, then it is repaired (UC-196) / además rompe un valor a propósito
./run.ps1 -Down        # stop everything and delete the data / bajar todo y borrar los datos
```

Needs Docker and Node 24 (only for the two small scripts in `tools/`). It creates `.env` with random passwords (git-ignored). / Necesita Docker y Node 24 (solo para los dos scripts de `tools/`). Crea `.env` con contraseñas al azar (ignorado por git).

| What / Qué | Where / Dónde |
|---|---|
| Metabase (dashboard "Faro: occupancy and revenue") | http://localhost:3100 |
| Airflow (DAG `faro_analytics`, paused; `run.ps1` runs it with `airflow dags test`) | http://localhost:8088 |
| Warehouse (PostgreSQL, db `faro_dw`, user `faro`) | localhost:5433 |

## Checks / Controles

```powershell
docker compose --profile tools run --rm tools bash -c "ruff check . && ruff format --check . && python -m pytest -q"
docker compose --profile tools run --rm tools bash -c "python -m faro_analytics.cli load-fixtures && /home/airflow/dbt-venv/bin/dbt build --project-dir dbt --profiles-dir dbt"
```

CI (`.github/workflows/ci.yml`) runs the same two commands plus `sqlfluff`. / CI corre los mismos dos comandos más `sqlfluff`.

## Docs

- `docs/dimensional-model.md`: star schema, grain, medallion layers, lineage. / Modelo en estrella, grano, capas medallion, linaje.
- `docs/elt-vs-etl.md`: why ELT. / Por qué ELT.
- `docs/data-contract.yaml`: the event contract (producer: Faro). / El contrato del evento (productor: Faro).

Pinned versions (2026-12-18): Airflow 3.4.1, dbt-core 1.12.8 + dbt-postgres 1.11.0, PostgreSQL 19, Metabase v0.66.1.2, azure-servicebus 7.15.0. / Versiones fijadas.

## Security / Seguridad

**EN:** Synthetic data only, for local development: ports are bound to `127.0.0.1`, passwords are random per machine in `.env` (git-ignored, never committed; a gitleaks scan of the files and of the history found nothing), the events carry no personal data (NFR-100). `tools/generate-bookings.mjs` uses the demo user of Faro's dev Keycloak realm, whose password is already public in the Faro repository. Not hardened for production: no TLS, Airflow with all-admins auth, Metabase with a dev admin.
**ES:** Solo datos sintéticos, para desarrollo local: los puertos escuchan en `127.0.0.1`, las contraseñas son al azar por máquina en `.env` (ignorado por git; un escaneo con gitleaks de los archivos y del historial no encontró nada) y los eventos no llevan datos personales. El usuario de demo de `generate-bookings.mjs` es el del realm de desarrollo de Faro, cuya clave ya es pública en el repo de Faro. Sin endurecer para producción.
