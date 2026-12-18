# ELT, not ETL / ELT y no ETL

Status: current

**EN:** Faro's events are small, already structured JSON, and the warehouse (PostgreSQL) can transform them with SQL. So the pipeline **extracts and loads first, transforms later (ELT)**: Airflow only copies each message untouched into `raw.booking_events` (bronze), and dbt does every transformation inside the warehouse (silver, gold). Why not ETL:
- **Replay.** Bronze keeps the original event. If a business rule changes (what counts as occupancy, how revenue treats refunds) we rebuild silver and gold from bronze; with ETL the original would be gone and we would have to ask Faro to resend.
- **One place for logic.** All the logic is SQL in dbt, versioned, tested and with lineage. With ETL part of it would live in Python code inside the DAG, where it is harder to test and read.
- **Idempotent load.** The bus delivers at least once; the load is a plain `insert ... on conflict do nothing` by message id, with no transformation that could fail halfway.
- **Scale.** The warehouse does set-based work better than a Python loop. At this size it does not matter; the design does not change if volume grows.
When ETL would be right: personal data that must not reach the warehouse (the events carry none, see NFR-100), or a target that cannot transform (a plain file store). Batch against streaming: the queue is drained every 15 minutes (batch); hourly dashboards do not need streaming. If a screen needed seconds of freshness, the same events could go to a stream processor.

**ES:** Los eventos de Faro son JSON chico y ya estructurado, y el almacén (PostgreSQL) los puede transformar con SQL. Por eso el pipeline **extrae y carga primero, transforma después (ELT)**: Airflow solo copia cada mensaje sin tocarlo a `raw.booking_events` (bronce) y dbt hace toda transformación dentro del almacén (plata, oro). Por qué no ETL:
- **Reproceso.** Bronce guarda el evento original. Si cambia una regla de negocio (qué cuenta como ocupación, cómo tratan los ingresos a los reembolsos) se reconstruyen plata y oro desde bronce; con ETL el original ya no estaría y habría que pedirle a Faro que reenvíe.
- **Un solo lugar para la lógica.** Toda la lógica es SQL en dbt, versionado, probado y con linaje. Con ETL parte viviría en código Python dentro del DAG, más difícil de probar y de leer.
- **Carga idempotente.** El bus entrega al menos una vez; la carga es un `insert ... on conflict do nothing` por id de mensaje, sin una transformación que pueda fallar a mitad.
- **Escala.** El almacén trabaja por conjuntos mejor que un ciclo de Python. A este tamaño no importa; el diseño no cambia si crece el volumen.
Cuándo ETL sería lo correcto: datos personales que no deben llegar al almacén (los eventos no llevan, ver NFR-100) o un destino que no sabe transformar (un almacén de archivos). Lote o streaming: la cola se vacía cada 15 minutos (lote); tableros por hora no necesitan streaming. Si una pantalla necesitara segundos de frescura, los mismos eventos podrían ir a un procesador de streams.
