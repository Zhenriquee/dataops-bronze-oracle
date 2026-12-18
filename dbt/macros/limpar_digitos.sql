{% macro limpar_digitos(col) -%}
REGEXP_REPLACE(TO_CHAR({{ col }}), '[^0-9]', '')
{%- endmacro %}
