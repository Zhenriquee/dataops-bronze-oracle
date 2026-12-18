{% macro decode_sn(col, valor_a='Ambos/Alternativo') -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'S' THEN 'Sim'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'N' THEN 'Não'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'A' THEN '{{ valor_a }}'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}

{% macro decode_tp_sexo(col) -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'M' THEN 'Masculino'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'F' THEN 'Feminino'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'I' THEN 'Indeterminado'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'A' THEN 'Ambos'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}

{% macro decode_tp_usuario(col) -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'T' THEN 'Titular'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'D' THEN 'Dependente'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'A' THEN 'Agregado'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}

{% macro decode_tp_estado_civil(col) -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'S' THEN 'Solteiro(a)'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'C' THEN 'Casado(a)'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'D' THEN 'Divorciado(a)'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'V' THEN 'Viúvo(a)'
    WHEN UPPER(TRIM(TO_CHAR({{ col }}))) = 'U' THEN 'União Estável'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}

{% macro decode_tp_natureza_juridica(col) -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN TRIM(TO_CHAR({{ col }})) = '1' THEN 'Individual ou Familiar'
    WHEN TRIM(TO_CHAR({{ col }})) = '2' THEN 'Coletivo Empresarial'
    WHEN TRIM(TO_CHAR({{ col }})) = '3' THEN 'Coletivo por Adesão'
    WHEN TRIM(TO_CHAR({{ col }})) = '4' THEN 'Coletivo Empresarial (Patrocinado)'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}

{% macro decode_tp_abrangencia(col) -%}
CASE
    WHEN {{ col }} IS NULL THEN NULL
    WHEN TRIM(TO_CHAR({{ col }})) = '1' THEN 'Nacional'
    WHEN TRIM(TO_CHAR({{ col }})) = '2' THEN 'Grupo de Estados'
    WHEN TRIM(TO_CHAR({{ col }})) = '3' THEN 'Estadual'
    WHEN TRIM(TO_CHAR({{ col }})) = '4' THEN 'Grupo de Municípios'
    WHEN TRIM(TO_CHAR({{ col }})) = '5' THEN 'Municipal'
    ELSE 'Não mapeado (' || TRIM(TO_CHAR({{ col }})) || ')'
END
{%- endmacro %}
