{# Read saved files. DuckDB stops with an error when no file matches, which is
   normal before the first OpenAQ run, so return an empty table instead. #}
{% macro read_store(pattern, columns) %}
    {%- set path = var('store') ~ '/' ~ pattern -%}
    {%- set found = 0 -%}
    {%- if execute -%}
        {%- set found = run_query("select count(*) from glob('" ~ path ~ "')").rows[0][0] -%}
    {%- endif -%}
    {%- if found > 0 -%}
        {%- if pattern.endswith('.json') -%}
            (select {{ columns.keys() | join(', ') }} from read_json('{{ path }}', columns = {
                {%- for name, type in columns.items() %}{{ name }}: '{{ type }}'{{ ', ' if not loop.last }}{% endfor -%} }))
        {%- else -%}
            read_parquet('{{ path }}', union_by_name = true)
        {%- endif -%}
    {%- else -%}
        (select {% for name, type in columns.items() %}null::{{ type }} as {{ name }}{{ ', ' if not loop.last }}{% endfor %} where false)
    {%- endif -%}
{% endmacro %}
