{{ config(materialized='view') }}

WITH fonte AS (
    SELECT
        CAST(CD_ESPECIALIDADE AS NUMBER(4, 0)) AS cd_especialidade,
        {{ limpar_texto('DS_ESPECIALIDADE', upper_case=true) }} AS ds_especialidade,
        {{ normalizar_chave_texto('DS_ESPECIALIDADE') }} AS ds_especialidade_chave,
        UPPER(TRIM(TO_CHAR(SN_DIVULGA))) AS sn_divulga,
        NVL(UPPER(TRIM(TO_CHAR(SN_DIVULGA))), 'N') AS sn_divulga_tratado,
        {{ decode_sn("NVL(UPPER(TRIM(TO_CHAR(SN_DIVULGA))), 'N')") }} AS ds_divulga_tratado,
        UPPER(TRIM(TO_CHAR(TP_SEXO))) AS tp_sexo,
        {{ decode_tp_sexo('TP_SEXO') }} AS ds_sexo,
        CAST(NR_IDADE_MINIMA AS NUMBER(3, 0)) AS nr_idade_minima,
        CAST(NR_IDADE_MAXIMA AS NUMBER(3, 0)) AS nr_idade_maxima_raw,
        {{ limpar_digitos('NR_CBOS') }} AS nr_cbos,
        {{ limpar_digitos('NR_CBOS_MONIT_TISS') }} AS nr_cbos_monit_tiss,
        TRIM(TO_CHAR(CD_PTU_ESPECIALIDADE)) AS cd_ptu_especialidade,
        CAST(DT_ALTERACAO AS DATE) AS dt_alteracao,
        {{ limpar_texto('CD_USUARIO_INCLUSAO', upper_case=true) }} AS cd_usuario_inclusao,
        CAST(DT_USUARIO_INCLUSAO AS DATE) AS dt_usuario_inclusao,
        CARREGADO_EM AS carregado_em,
        SISTEMA_ORIGEM AS sistema_origem
    FROM {{ source('bronze_mvprd', 'dbaps_especialidade') }}
    -- Excluídas na Silver: NR_ORDEM_SIP e DT_INATIVACAO (100% nulas no diagnóstico)
)

SELECT
    cd_especialidade,
    ds_especialidade,
    ds_especialidade_chave,
    sn_divulga,
    sn_divulga_tratado,
    ds_divulga_tratado,
    tp_sexo,
    ds_sexo,
    nr_idade_minima,
    CASE WHEN nr_idade_maxima_raw = 999 THEN NULL ELSE nr_idade_maxima_raw END AS nr_idade_maxima,
    CASE WHEN nr_idade_maxima_raw = 999 THEN 1 ELSE 0 END AS fl_sem_limite_idade,
    nr_cbos,
    nr_cbos_monit_tiss,
    COALESCE(nr_cbos, nr_cbos_monit_tiss) AS nr_cbos_consolidado,
    CASE
        WHEN nr_cbos IS NOT NULL AND nr_cbos_monit_tiss IS NOT NULL AND nr_cbos <> nr_cbos_monit_tiss THEN 1
        ELSE 0
    END AS fl_cbos_divergente,
    cd_ptu_especialidade,
    dt_alteracao,
    cd_usuario_inclusao,
    dt_usuario_inclusao,
    CASE WHEN cd_especialidade < 0 THEN 1 ELSE 0 END AS fl_registro_tecnico,
    carregado_em,
    sistema_origem
FROM fonte
