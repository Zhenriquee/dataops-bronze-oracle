{% macro limpar_texto(col, upper_case=true, remover_acentos=false) -%}
{%- set expr -%}
TRIM(
    REGEXP_REPLACE(
        REPLACE(
            REPLACE(
                REPLACE(
                    REPLACE(TO_CHAR({{ col }}), CHR(13), ' '),
                    CHR(10), ' '
                ),
                CHR(9), ' '
            ),
            UNISTR('\00A0'), ' '
        ),
        ' +',
        ' '
    )
)
{%- endset -%}
{%- if remover_acentos -%}
    {%- set expr -%}
TRANSLATE(
    {{ expr }},
    'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ',
    'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC'
)
    {%- endset -%}
{%- endif -%}
{%- if upper_case -%}
UPPER({{ expr }})
{%- else -%}
{{ expr }}
{%- endif -%}
{%- endmacro %}
