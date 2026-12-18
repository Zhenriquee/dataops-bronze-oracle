{% macro normalizar_chave_texto(col) -%}
TRIM(
    REGEXP_REPLACE(
        REGEXP_REPLACE(
            {{ limpar_texto(col, upper_case=true, remover_acentos=true) }},
            '[^A-Z0-9 ]',
            ' '
        ),
        ' +',
        ' '
    )
)
{%- endmacro %}
