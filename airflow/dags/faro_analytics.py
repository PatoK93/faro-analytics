"""DAG faro_analytics (UC-193, UC-198).

EN: ELT in two tasks. 1) drain_queue loads the raw events into bronze (raw.booking_events), from Faro's queue or from the sample file. 2) dbt_build transforms
    them inside the warehouse into silver and gold and runs every data-quality test: if one fails the task fails and the DAG run is red (UC-196).
ES: ELT en dos tareas. 1) drain_queue carga los eventos crudos en bronce (raw.booking_events), desde la cola de Faro o desde el archivo de ejemplo. 2) dbt_build los
    transforma dentro del almacén en plata y oro y corre todos los tests de calidad: si uno falla, la tarea falla y la corrida del DAG queda en rojo (UC-196).
"""

from __future__ import annotations

import os
from pathlib import Path

import pendulum
from airflow.providers.standard.operators.bash import BashOperator
from airflow.sdk import dag, task

QUEUE = "analytics.events"
DBT = os.environ.get("DBT_BIN", "dbt")
DBT_ARGS = "--project-dir /opt/faro/dbt --profiles-dir /opt/faro/dbt"


@dag(
    dag_id="faro_analytics",
    schedule="*/15 * * * *",
    start_date=pendulum.datetime(2026, 12, 1, tz="UTC"),
    catchup=False,
    max_active_runs=1,
    tags=["faro", "elt"],
)
def faro_analytics():
    @task
    def drain_queue() -> dict[str, int]:
        import psycopg

        from faro_analytics.ingest import drain_service_bus, load_rows, read_fixtures

        with psycopg.connect(os.environ["WAREHOUSE_DSN"]) as connection:
            if os.environ.get("EVENTS_SOURCE", "fixtures") == "servicebus":
                read, inserted = drain_service_bus(os.environ["SERVICEBUS_CONNECTION_STRING"], QUEUE, connection)
            else:
                rows = read_fixtures(Path("/opt/faro/fixtures/events.jsonl"), QUEUE)
                inserted = load_rows(connection, rows)
                connection.commit()
                read = len(rows)
        return {"read": read, "inserted": inserted}

    dbt_build = BashOperator(task_id="dbt_build", bash_command=f"{DBT} build {DBT_ARGS}")

    drain_queue() >> dbt_build


faro_analytics()
