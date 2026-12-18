# Mapa Vivo de Domínios da Camada Prata (`DBCAU.LAKE_PRATA`)

## Domínios Ativos

| Domínio | Nível | Tabelas Origem (`MVPRD.DBAPS`) | Dataset Gatilho (`AND`) | Datasets Referência | Outlet |
| :--- | :---: | :--- | :--- | :--- | :--- |
| `referencias_geograficas` | `base` | `MUNICIPIO` | `bronze://mvprd/dbaps_municipio` | — | `silver://referencias_geograficas` |
| `produtos_planos` | `base` | `PLANO` | `bronze://mvprd/dbaps_plano` | — | `silver://produtos_planos` |
| `rede_especialidades` | `base` | `ESPECIALIDADE` | `bronze://mvprd/dbaps_especialidade` | — | `silver://rede_especialidades` |
| `beneficiarios_contratos` | `composto` | `CARTEIRA_CONTRATO`, `CONTRATO`, `USUARIO`, `DESLIGAMENTO` | `bronze://mvprd/dbaps_{carteira_contrato,contrato,usuario,desligamento}` | `silver://referencias_geograficas`, `silver://produtos_planos` | `silver://beneficiarios_contratos` |

## Roadmap de Expansão Futura (Não Instanciados)
* **Expansão de `referencias_geograficas`:** `ZONA`, `CEP_LOCALIDADES`, `PAIS`, `FERIADO`.
* **Expansão de `produtos_planos`:** `CONTRATO_CATEGORIA`, `CATEGORIA`, `TIP_PLANO`, `TIP_ACOMODACAO`, `GRUPO_FAIXA_ETARIA`.
* **Expansão de `rede_especialidades`:** `PRESTADOR`, `ESPECIALIDADE_PRESTADOR`, `PROCEDIMENTO`, `GUIA`.
* **Novos domínios planejados:** `faturamento_contas` (`MVPRD`), `financeiro_cobranca` (`PIRAMIDE`/`MVPRD`), `assistencial_prontuario` (`PRD`/`INFOMED`).
