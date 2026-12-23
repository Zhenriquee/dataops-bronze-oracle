{{ config(materialized='view') }}

SELECT
    CAST(CD_TIP_PRESTADOR AS NUMBER(2, 0)) AS codigo_tipo_prestador,
    {{ anular_sentinela(limpar_texto('NM_PRESTADOR', upper_case=true)) }} AS nome_tipo_prestador,
    {{ decode_sn('SN_RECEBE_DIRETO') }} AS indicador_recebe_direto,
    {{ decode_sn('SN_AGENDA') }} AS indicador_usa_agenda,
    UPPER(TRIM(TO_CHAR(TP_TIP_PRESTADOR))) AS codigo_categoria_tipo_prestador,
    UPPER(TRIM(TO_CHAR(CD_PTU_TIPO_PRESTADOR))) AS codigo_ptu_tipo_prestador,
    {{ decode_sn('SN_OBRIGA_CPFCNPJ') }} AS indicador_obriga_cpf_cnpj,
    UPPER(TRIM(TO_CHAR(TP_CONTABILIZA_VALOR))) AS tipo_contabiliza_valor,
    UPPER(TRIM(TO_CHAR(CD_ATO))) AS codigo_ato_medico,
    CARREGADO_EM AS carregado_em,
    SISTEMA_ORIGEM AS sistema_origem
FROM {{ source('bronze_mvprd', 'dbaps_tip_prestador') }}
