-- Grao e o CLIENTE, nao a UC: quem reclama na ouvidoria e a pessoa, e ela pode ter varias UCs.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_gold}.saude_cliente (
  id_cliente                 COMMENT 'Cliente (titular). Um cliente pode ter varias unidades consumidoras',
  id_conjunto                COMMENT 'Conjunto eletrico do chamado mais recente do cliente',
  nome_conjunto              COMMENT 'Nome do conjunto eletrico do chamado mais recente',
  bairro                     COMMENT 'Bairro da UC do chamado mais recente',
  qtd_chamados               COMMENT 'Total de ligacoes do cliente para a central de atendimento',
  qtd_ucs_com_chamado        COMMENT 'Quantas UCs diferentes do cliente geraram chamado',
  qtd_chamados_negativos     COMMENT 'Chamados com tom de insatisfacao',
  proporcao_negativa         COMMENT 'Fracao dos chamados com tom de insatisfacao, de 0 a 1',
  qtd_mencoes_ouvidoria      COMMENT 'Chamados em que o cliente citou ouvidoria, ANEEL, Procon ou processo',
  qtd_chamados_risco_saude   COMMENT 'Chamados com relato de risco a saude ou seguranca (oxigenio, dialise, faisca, incendio)',
  qtd_urgencia_alta          COMMENT 'Chamados classificados com urgencia alta',
  reincidente                COMMENT 'O cliente ligou 3 vezes ou mais dentro de 30 dias',
  motivo_predominante        COMMENT 'Motivo mais frequente das ligacoes do cliente',
  ultimo_equipamento_citado  COMMENT 'Ultimo equipamento de rede mencionado pelo cliente',
  ultima_fala                COMMENT 'Transcricao do chamado mais recente, ja sem nome, CPF e telefone',
  primeiro_chamado_em        COMMENT 'Data e hora do primeiro chamado',
  ultimo_chamado_em          COMMENT 'Data e hora do chamado mais recente',
  risco_ouvidoria            COMMENT 'Risco de o cliente abrir reclamacao na ouvidoria. alto, medio ou baixo'
)
COMMENT 'Saude do relacionamento com cada cliente, a partir das ligacoes para a central. Aponta quem esta em rota de reclamacao na ouvidoria para ser contatado antes.'
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  id_cliente,
  max_by(id_conjunto, abertura)                                  AS id_conjunto,
  max_by(nome_conjunto, abertura)                                AS nome_conjunto,
  max_by(bairro, abertura)                                       AS bairro,
  count(*)                                                       AS qtd_chamados,
  count(DISTINCT id_uc)                                          AS qtd_ucs_com_chamado,
  count_if(sentimento = 'negative')                              AS qtd_chamados_negativos,
  round(qtd_chamados_negativos / qtd_chamados, 2)                AS proporcao_negativa,
  count_if(ameacou_ouvidoria)                                    AS qtd_mencoes_ouvidoria,
  count_if(risco_a_saude)                                        AS qtd_chamados_risco_saude,
  count_if(urgencia = 'alta')                                    AS qtd_urgencia_alta,
  max(chamados_em_30_dias) >= 3                                  AS reincidente,
  -- deterministico: em empate, sempre o mesmo motivo
  mode(motivo, true)                                             AS motivo_predominante,
  max_by(equipamento_citado, CASE WHEN equipamento_citado IS NOT NULL THEN abertura END) AS ultimo_equipamento_citado,
  max_by(transcricao_anonimizada, abertura)                      AS ultima_fala,
  min(abertura)                                                  AS primeiro_chamado_em,
  max(abertura)                                                  AS ultimo_chamado_em,
  CASE
    WHEN qtd_mencoes_ouvidoria > 0                           THEN 'alto'
    WHEN reincidente AND qtd_chamados_negativos > 0          THEN 'medio'
    WHEN qtd_chamados_risco_saude > 0                        THEN 'medio'
    ELSE 'baixo'
  END                                                            AS risco_ouvidoria
FROM (
  SELECT
    *,
    count(*) OVER (PARTITION BY id_cliente ORDER BY unix_date(data_chamado)
                   RANGE BETWEEN 29 PRECEDING AND CURRENT ROW) AS chamados_em_30_dias
  FROM ${catalogo}.${schema_silver}.chamados_enriquecidos
)
GROUP BY id_cliente;
