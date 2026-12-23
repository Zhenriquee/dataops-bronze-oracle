{% macro classificar_tipo_procedimento(col_tp_gru_pro, col_tp_natureza) -%}
CASE
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) IN ('SP', 'SD') THEN 'PROCEDIMENTO'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'MT' THEN 'MATERIAL'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'MD' THEN 'MEDICAMENTO'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'OP' THEN 'ÓRTESE, PRÓTESE E MAT. ESP.'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'OT' THEN 'ÓRTESE E PRÓTESE'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'ME' THEN 'MATERIAIS ESPECIAIS'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'TE' THEN 'TERAPIA'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'DI' THEN 'DIÁRIA'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'SH'
     AND TRIM(TO_CHAR({{ col_tp_natureza }})) IN ('9', '10', '11', '12') THEN 'DIÁRIA'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'TX' THEN 'TAXA'
    WHEN UPPER(TRIM(TO_CHAR({{ col_tp_gru_pro }}))) = 'SH'
     AND TRIM(TO_CHAR({{ col_tp_natureza }})) IN ('13', '14', '15', '16', '17', '18') THEN 'TAXA'
    ELSE 'INDEFINIDO'
END
{%- endmacro %}
