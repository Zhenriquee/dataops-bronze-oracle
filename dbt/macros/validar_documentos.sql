{% macro validar_cpf_dv(col_11) -%}
CASE
    WHEN {{ col_11 }} IS NULL THEN NULL
    WHEN NOT REGEXP_LIKE({{ col_11 }}, '^[0-9]{11}$') THEN 0
    WHEN REGEXP_LIKE({{ col_11 }}, '^([0-9])\1{10}$') THEN 0
    WHEN (
        CASE
            WHEN MOD(
                TO_NUMBER(SUBSTR({{ col_11 }}, 1, 1)) * 10 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 2, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 3, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 4, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 5, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 6, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 7, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 8, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 9, 1)) * 2,
                11
            ) < 2 THEN 0
            ELSE 11 - MOD(
                TO_NUMBER(SUBSTR({{ col_11 }}, 1, 1)) * 10 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 2, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 3, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 4, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 5, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 6, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 7, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 8, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 9, 1)) * 2,
                11
            )
        END = TO_NUMBER(SUBSTR({{ col_11 }}, 10, 1))
        AND
        CASE
            WHEN MOD(
                TO_NUMBER(SUBSTR({{ col_11 }}, 1, 1)) * 11 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 2, 1)) * 10 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 3, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 4, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 5, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 6, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 7, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 8, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 9, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 10, 1)) * 2,
                11
            ) < 2 THEN 0
            ELSE 11 - MOD(
                TO_NUMBER(SUBSTR({{ col_11 }}, 1, 1)) * 11 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 2, 1)) * 10 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 3, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 4, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 5, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 6, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 7, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 8, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 9, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_11 }}, 10, 1)) * 2,
                11
            )
        END = TO_NUMBER(SUBSTR({{ col_11 }}, 11, 1))
    ) THEN 1
    ELSE 0
END
{%- endmacro %}

{% macro validar_cnpj_dv(col_14) -%}
CASE
    WHEN {{ col_14 }} IS NULL THEN NULL
    WHEN NOT REGEXP_LIKE({{ col_14 }}, '^[0-9]{14}$') THEN 0
    WHEN REGEXP_LIKE({{ col_14 }}, '^([0-9])\1{13}$') THEN 0
    WHEN (
        CASE
            WHEN MOD(
                TO_NUMBER(SUBSTR({{ col_14 }}, 1, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 2, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 3, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 4, 1)) * 2 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 5, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 6, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 7, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 8, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 9, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 10, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 11, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 12, 1)) * 2,
                11
            ) < 2 THEN 0
            ELSE 11 - MOD(
                TO_NUMBER(SUBSTR({{ col_14 }}, 1, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 2, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 3, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 4, 1)) * 2 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 5, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 6, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 7, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 8, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 9, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 10, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 11, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 12, 1)) * 2,
                11
            )
        END = TO_NUMBER(SUBSTR({{ col_14 }}, 13, 1))
        AND
        CASE
            WHEN MOD(
                TO_NUMBER(SUBSTR({{ col_14 }}, 1, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 2, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 3, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 4, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 5, 1)) * 2 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 6, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 7, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 8, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 9, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 10, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 11, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 12, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 13, 1)) * 2,
                11
            ) < 2 THEN 0
            ELSE 11 - MOD(
                TO_NUMBER(SUBSTR({{ col_14 }}, 1, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 2, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 3, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 4, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 5, 1)) * 2 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 6, 1)) * 9 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 7, 1)) * 8 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 8, 1)) * 7 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 9, 1)) * 6 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 10, 1)) * 5 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 11, 1)) * 4 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 12, 1)) * 3 +
                TO_NUMBER(SUBSTR({{ col_14 }}, 13, 1)) * 2,
                11
            )
        END = TO_NUMBER(SUBSTR({{ col_14 }}, 14, 1))
    ) THEN 1
    ELSE 0
END
{%- endmacro %}

{% macro validar_cns_dv(col_15) -%}
CASE
    WHEN {{ col_15 }} IS NULL THEN NULL
    WHEN NOT REGEXP_LIKE({{ col_15 }}, '^[1-9][0-9]{14}$') THEN 0
    WHEN MOD(
        TO_NUMBER(SUBSTR({{ col_15 }}, 1, 1)) * 15 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 2, 1)) * 14 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 3, 1)) * 13 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 4, 1)) * 12 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 5, 1)) * 11 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 6, 1)) * 10 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 7, 1)) * 9 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 8, 1)) * 8 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 9, 1)) * 7 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 10, 1)) * 6 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 11, 1)) * 5 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 12, 1)) * 4 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 13, 1)) * 3 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 14, 1)) * 2 +
        TO_NUMBER(SUBSTR({{ col_15 }}, 15, 1)) * 1,
        11
    ) = 0 THEN 1
    ELSE 0
END
{%- endmacro %}

{% macro validar_ibge_dv(col_7) -%}
CASE
    WHEN {{ col_7 }} IS NULL THEN NULL
    WHEN NOT REGEXP_LIKE({{ col_7 }}, '^[0-9]{7}$') THEN 0
    WHEN {{ col_7 }} IN (
        '2201919', '2202251', '2201988', '2611533',
        '3117836', '3152131', '4305871', '5203939', '5203962'
    ) THEN 1
    WHEN MOD(
        10 - MOD(
            TO_NUMBER(SUBSTR({{ col_7 }}, 1, 1)) +
            TRUNC((TO_NUMBER(SUBSTR({{ col_7 }}, 2, 1)) * 2) / 10) + MOD(TO_NUMBER(SUBSTR({{ col_7 }}, 2, 1)) * 2, 10) +
            TO_NUMBER(SUBSTR({{ col_7 }}, 3, 1)) +
            TRUNC((TO_NUMBER(SUBSTR({{ col_7 }}, 4, 1)) * 2) / 10) + MOD(TO_NUMBER(SUBSTR({{ col_7 }}, 4, 1)) * 2, 10) +
            TO_NUMBER(SUBSTR({{ col_7 }}, 5, 1)) +
            TRUNC((TO_NUMBER(SUBSTR({{ col_7 }}, 6, 1)) * 2) / 10) + MOD(TO_NUMBER(SUBSTR({{ col_7 }}, 6, 1)) * 2, 10),
            10
        ),
        10
    ) = TO_NUMBER(SUBSTR({{ col_7 }}, 7, 1)) THEN 1
    ELSE 0
END
{%- endmacro %}
