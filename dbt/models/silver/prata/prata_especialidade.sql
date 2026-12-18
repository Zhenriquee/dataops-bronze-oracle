{{ config(materialized='table') }}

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
    nr_idade_maxima,
    fl_sem_limite_idade,
    nr_cbos,
    nr_cbos_monit_tiss,
    nr_cbos_consolidado,
    fl_cbos_divergente,
    cd_ptu_especialidade,
    dt_alteracao,
    cd_usuario_inclusao,
    dt_usuario_inclusao,
    fl_registro_tecnico,
    carregado_em,
    sistema_origem
FROM {{ ref('stg_mvprd__especialidade') }}
