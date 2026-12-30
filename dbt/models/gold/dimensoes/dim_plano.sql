{{
    config(
        materialized='table',
        post_hook=[
            "{{ oracle_create_index('ux_dim_plano_sk', ['sk_plano'], unique=true) }}",
            "{{ oracle_create_index('ux_dim_plano_cd', ['codigo_plano'], unique=true) }}"
        ]
    )
}}

SELECT
    CAST('-1' AS VARCHAR2(32)) AS sk_plano,
    CAST(-1 AS NUMBER(20, 0)) AS codigo_plano,
    'Não informado / Não aplicável' AS nome_plano,
    'Não informado' AS status_ativo,
    'Não informado' AS possui_registro_ans,
    CAST(NULL AS VARCHAR2(20)) AS numero_registro_ans,
    CAST(0 AS NUMBER(1, 0)) AS flag_registro_ans_invalido,
    'Não informado' AS tipo_natureza_juridica,
    'Não informado' AS tipo_cobertura_oferecida,
    'Não informado' AS tipo_abrangencia_geografica,
    'Não informado' AS indicador_odontologico,
    'Não informado' AS indicador_plano_adaptado,
    'Não informado' AS indicador_envio_sib,
    'Não informado' AS indicador_envio_sip,
    'Não informado' AS indicador_envio_diops,
    CAST(NULL AS NUMBER(4, 0)) AS codigo_empresa_operadora,
    CAST(1 AS NUMBER(1, 0)) AS flag_registro_tecnico,
    CAST(SYSTIMESTAMP AS TIMESTAMP) AS carregado_em,
    'SENTINELA' AS sistema_origem
FROM DUAL

UNION ALL

SELECT
    {{ gerar_sk(['codigo_plano']) }} AS sk_plano,
    codigo_plano,
    nome_plano,
    status_ativo,
    possui_registro_ans,
    numero_registro_ans,
    flag_registro_ans_invalido,
    tipo_natureza_juridica,
    tipo_cobertura_oferecida,
    tipo_abrangencia_geografica,
    indicador_odontologico,
    indicador_plano_adaptado,
    indicador_envio_sib,
    indicador_envio_sip,
    indicador_envio_diops,
    codigo_empresa_operadora,
    flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('dbaps_plano') }}
WHERE codigo_plano <> -1
