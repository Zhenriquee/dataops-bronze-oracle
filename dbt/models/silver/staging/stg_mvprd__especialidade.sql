{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_ESPECIALIDADE AS NUMBER(4, 0)) AS codigo_especialidade,
        {{ limpar_texto('DS_ESPECIALIDADE', upper_case=true) }} AS nome_especialidade,
        {{ normalizar_chave_texto('DS_ESPECIALIDADE') }} AS nome_especialidade_chave,
        {{ decode_sn("NVL(UPPER(TRIM(TO_CHAR(SN_DIVULGA))), 'N')") }} AS indicador_divulgacao,
        {{ decode_tp_sexo('TP_SEXO') }} AS descricao_sexo_permitido,
        CAST(NR_IDADE_MINIMA AS NUMBER(3, 0)) AS idade_minima,
        CAST(NR_IDADE_MAXIMA AS NUMBER(3, 0)) AS idade_maxima_raw,
        {{ limpar_digitos('NR_CBOS') }} AS numero_cbos,
        {{ limpar_digitos('NR_CBOS_MONIT_TISS') }} AS numero_cbos_monitoramento_tiss,
        TRIM(TO_CHAR(CD_PTU_ESPECIALIDADE)) AS codigo_ptu_especialidade,
        CAST(DT_ALTERACAO AS DATE) AS data_alteracao,
        {{ limpar_texto('CD_USUARIO_INCLUSAO', upper_case=true) }} AS codigo_usuario_inclusao,
        CAST(DT_USUARIO_INCLUSAO AS DATE) AS data_inclusao_usuario,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_especialidade') }}
    -- Excluídas na Silver: NR_ORDEM_SIP e DT_INATIVACAO (100% nulas no diagnóstico)
)

SELECT
    codigo_especialidade,
    nome_especialidade,
    nome_especialidade_chave,
    indicador_divulgacao,
    descricao_sexo_permitido,
    idade_minima,
    CASE WHEN idade_maxima_raw = 999 THEN NULL ELSE idade_maxima_raw END AS idade_maxima,
    CASE WHEN idade_maxima_raw = 999 THEN 1 ELSE 0 END AS flag_sem_limite_idade,
    numero_cbos,
    numero_cbos_monitoramento_tiss,
    COALESCE(numero_cbos, numero_cbos_monitoramento_tiss) AS numero_cbos_consolidado,
    CASE
        WHEN numero_cbos IS NOT NULL AND numero_cbos_monitoramento_tiss IS NOT NULL AND numero_cbos <> numero_cbos_monitoramento_tiss THEN 1
        ELSE 0
    END AS flag_cbos_divergente,
    codigo_ptu_especialidade,
    data_alteracao,
    codigo_usuario_inclusao,
    data_inclusao_usuario,
    CASE WHEN codigo_especialidade < 0 THEN 1 ELSE 0 END AS flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM fonte
