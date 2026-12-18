# faro-analytics: agent instructions / instrucciones para agentes

Status: current

**EN:** Sister project of Faro (`../Faro`, read its `AGENTS.md` premises: bilingual docs, branches and PRs, no secrets, free or local only, no Python on the PC). Python, dbt and sqlfluff run only in containers (`docker compose --profile tools run --rm tools ...`). The event contract is owned by Faro (`src/Faro.Bookings.Contracts/AnalyticsEvents.cs`, `docs/analytics-events.md` there): change both sides together and bump the message version on a breaking change.
**ES:** Proyecto hermano de Faro (`../Faro`, leer las premisas de su `AGENTS.md`: docs bilingües, ramas y PR, sin secretos, solo gratis o local, sin Python en la PC). Python, dbt y sqlfluff corren solo en contenedores. El contrato del evento es de Faro: cambiar los dos lados juntos y subir la versión del mensaje ante un cambio incompatible.

Layout / Estructura: `airflow/dags` (DAG), `src/faro_analytics` (carga a bronce), `dbt/` (silver, gold, tests), `warehouse/init` (bronce), `fixtures` (eventos de ejemplo), `tools` (scripts Node), `run.ps1` (todo de punta a punta).
