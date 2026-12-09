{#
  Decides which Snowflake schema each model is built in.

  By default dbt would name schemas "<target schema>_<custom schema>", e.g. PROD_GOLD.
  We want clean names in production and a separate sandbox in development:

      target = prod  ->  SILVER,      GOLD
      target = dev   ->  DEV_SILVER,  DEV_GOLD

  Power BI analogy: dev = your Desktop file, prod = the published dataset.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim | upper }}
    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim | upper }}
    {%- endif -%}
{%- endmacro %}
