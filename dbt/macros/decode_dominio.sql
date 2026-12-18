{% macro decode_sn(col, valor_a='Ambos/Alternativo') -%}
DECODE(UPPER(TRIM(TO_CHAR({{ col }}))), 'S', 'Sim', 'N', 'Não', 'A', '{{ valor_a }}', NULL)
{%- endmacro %}

{% macro decode_tp_sexo(col) -%}
DECODE(UPPER(TRIM(TO_CHAR({{ col }}))), 'M', 'Masculino', 'F', 'Feminino', 'I', 'Indeterminado', NULL)
{%- endmacro %}

{% macro decode_tp_usuario(col) -%}
DECODE(UPPER(TRIM(TO_CHAR({{ col }}))), 'T', 'Titular', 'D', 'Dependente', 'A', 'Agregado', NULL)
{%- endmacro %}

{% macro decode_tp_natureza_juridica(col) -%}
DECODE(
    TRIM(TO_CHAR({{ col }})),
    '1', 'Individual ou Familiar',
    '2', 'Coletivo Empresarial',
    '3', 'Coletivo por Adesão',
    '4', 'Coletivo Empresarial (Patrocinado)',
    TRIM(TO_CHAR({{ col }}))
)
{%- endmacro %}

{% macro decode_tp_abrangencia(col) -%}
DECODE(
    TRIM(TO_CHAR({{ col }})),
    '1', 'Nacional',
    '2', 'Grupo de Estados',
    '3', 'Estadual',
    '4', 'Grupo de Municípios',
    '5', 'Municipal',
    TRIM(TO_CHAR({{ col }}))
)
{%- endmacro %}
