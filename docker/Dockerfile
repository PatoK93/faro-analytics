# One image for Airflow and for the tools (ruff, sqlfluff, pytest): Python lives only in containers (NFR-104).
# Una imagen para Airflow y para las herramientas (ruff, sqlfluff, pytest): Python vive solo en contenedores (NFR-104).
FROM apache/airflow:3.4.1 AS airflow
USER airflow
# dbt in its own virtualenv so its dependencies never fight Airflow's. / dbt en su propio virtualenv para que sus dependencias no choquen con las de Airflow.
RUN python -m venv /home/airflow/dbt-venv \
 && /home/airflow/dbt-venv/bin/pip install --no-cache-dir dbt-core==1.12.8 dbt-postgres==1.11.0
RUN pip install --no-cache-dir azure-servicebus==7.15.0 "psycopg[binary]==3.3.10"
ENV PYTHONPATH=/opt/faro/src DBT_BIN=/home/airflow/dbt-venv/bin/dbt

FROM airflow AS tools
RUN pip install --no-cache-dir ruff==0.17.8 pytest \
 && /home/airflow/dbt-venv/bin/pip install --no-cache-dir sqlfluff==4.6.1 sqlfluff-templater-dbt==4.6.1
