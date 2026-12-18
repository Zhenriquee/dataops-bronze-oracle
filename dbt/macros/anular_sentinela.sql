{% macro anular_sentinela(col, lista_sentinelas=none) -%}
{%- set sentinelas = lista_sentinelas if lista_sentinelas is not none else [
    '0', '-', '.', '..', 'N/A', 'NA', 'NI', 'SEM INFO',
    'NAO INFORMADO', 'NÃO INFORMADO', 'NULL', 'NENHUM', '?', '*', '--', '_'
] -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) IN (
        {%- for s in sentinelas -%}
        '{{ s }}'{% if not loop.last %}, {% endif %}
        {%- endfor -%}
    ) THEN NULL
    ELSE {{ col }}
END
{%- endmacro %}
