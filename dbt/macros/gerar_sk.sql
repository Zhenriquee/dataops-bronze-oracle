{% macro gerar_sk(cols) -%}
RAWTOHEX(
    STANDARD_HASH(
        {%- for col in cols -%}
        COALESCE(TO_CHAR({{ col }}), '__NULL__'){% if not loop.last %} || '|' || {% endif %}
        {%- endfor -%},
        'MD5'
    )
)
{%- endmacro %}
