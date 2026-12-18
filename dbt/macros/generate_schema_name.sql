{#- Use the schema name from dbt_project.yml as is (silver, gold), not <target schema>_silver. / Usar el nombre de schema de dbt_project.yml tal cual (silver, gold), no <schema destino>_silver. -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim }}{%- endif -%}
{%- endmacro %}
