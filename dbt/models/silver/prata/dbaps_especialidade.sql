{{ config(materialized='table') }}

SELECT
    codigo_especialidade,
    nome_especialidade,
    nome_especialidade_chave,
    indicador_divulgacao,
    descricao_sexo_permitido,
    idade_minima,
    idade_maxima,
    flag_sem_limite_idade,
    numero_cbos,
    numero_cbos_monitoramento_tiss,
    numero_cbos_consolidado,
    flag_cbos_divergente,
    codigo_ptu_especialidade,
    data_alteracao,
    codigo_usuario_inclusao,
    data_inclusao_usuario,
    flag_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__especialidade') }}
