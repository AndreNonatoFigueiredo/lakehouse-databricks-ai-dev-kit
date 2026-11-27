-- Cada bloco e agregado separado e unido por FULL OUTER JOIN: dia com interrupcao e sem
-- chamado existe, e o contrario tambem. Um join comum comeria justamente esses dias.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_gold}.painel_operacional_dia (
  id_conjunto                COMMENT 'Codigo do conjunto eletrico',
  dia                        COMMENT 'Dia de operacao',
  nome_conjunto              COMMENT 'Nome do conjunto eletrico',
  municipio                  COMMENT 'Municipio do conjunto',
  qtd_interrupcoes           COMMENT 'Interrupcoes de 3 minutos ou mais iniciadas no dia',
  uc_horas_interrompidas     COMMENT 'Horas sem energia multiplicadas pelas UCs atingidas no dia',
  ucs_afetadas               COMMENT 'Soma de UCs atingidas pelas interrupcoes do dia',
  maior_duracao_horas        COMMENT 'Duracao da pior interrupcao do dia, em horas',
  qtd_chamados               COMMENT 'Ligacoes recebidas no dia',
  qtd_chamados_negativos     COMMENT 'Ligacoes do dia com tom de insatisfacao',
  qtd_mencoes_ouvidoria      COMMENT 'Ligacoes do dia que citaram ouvidoria, ANEEL, Procon ou processo',
  qtd_chamados_risco_saude   COMMENT 'Ligacoes do dia com relato de risco a saude ou seguranca',
  consumo_total_kwh          COMMENT 'Consumo total do conjunto no dia, em kWh, so leituras validas',
  ucs_com_leitura            COMMENT 'UCs com leitura valida de consumo no dia',
  ucs_prioridade_alta        COMMENT 'UCs do conjunto hoje em prioridade alta de inspecao',
  acao_recomendada           COMMENT 'O que o gestor de operacoes deve fazer primeiro, em ordem de gravidade'
)
COMMENT 'Painel diario de operacao por conjunto eletrico: o que aconteceu na rede, no atendimento e no consumo, e qual acao vem primeiro.'
AS WITH rede AS (
  SELECT id_conjunto, data_evento AS dia,
         count(*)                    AS qtd_interrupcoes,
         sum(uc_horas_interrompidas) AS uc_horas_interrompidas,
         sum(qtd_ucs_afetadas)       AS ucs_afetadas,
         max(duracao_horas)          AS maior_duracao_horas
  FROM ${catalogo}.${schema_silver}.interrupcoes_validas
  GROUP BY ALL
),
atendimento AS (
  SELECT id_conjunto, data_chamado AS dia,
         count(*)                          AS qtd_chamados,
         count_if(sentimento = 'negative') AS qtd_chamados_negativos,
         count_if(ameacou_ouvidoria)       AS qtd_mencoes_ouvidoria,
         count_if(risco_a_saude)           AS qtd_chamados_risco_saude
  FROM ${catalogo}.${schema_silver}.chamados_enriquecidos
  GROUP BY ALL
),
consumo AS (
  SELECT id_conjunto, data AS dia,
         round(sum(consumo_kwh), 1) AS consumo_total_kwh,
         count(*)                   AS ucs_com_leitura
  FROM ${catalogo}.${schema_silver}.consumo_diario
  GROUP BY ALL
)
SELECT
  id_conjunto,
  dia,
  u.nome_conjunto,
  u.municipio,
  coalesce(qtd_interrupcoes, 0)         AS qtd_interrupcoes,
  coalesce(uc_horas_interrompidas, 0)   AS uc_horas_interrompidas,
  coalesce(ucs_afetadas, 0)             AS ucs_afetadas,
  maior_duracao_horas,
  coalesce(qtd_chamados, 0)             AS qtd_chamados,
  coalesce(qtd_chamados_negativos, 0)   AS qtd_chamados_negativos,
  coalesce(qtd_mencoes_ouvidoria, 0)    AS qtd_mencoes_ouvidoria,
  coalesce(qtd_chamados_risco_saude, 0) AS qtd_chamados_risco_saude,
  consumo_total_kwh,
  ucs_com_leitura,
  coalesce(p.ucs_prioridade_alta, 0)    AS ucs_prioridade_alta,
  -- ordem de quem olha a operacao: gente em risco, ouvidoria, rede, inspecao
  CASE
    WHEN qtd_chamados_risco_saude > 0 THEN 'Retornar primeiro aos chamados com risco a saude ou seguranca'
    WHEN qtd_mencoes_ouvidoria > 0    THEN 'Contatar clientes que citaram ouvidoria antes da reclamacao formal'
    WHEN qtd_interrupcoes > 0         THEN 'Acompanhar recomposicao da rede e comunicar os clientes atingidos'
    WHEN ucs_prioridade_alta > 0      THEN 'Programar visita tecnica as UCs em prioridade alta'
    ELSE 'Sem acao pendente'
  END AS acao_recomendada
FROM rede
FULL OUTER JOIN atendimento USING (id_conjunto, dia)
FULL OUTER JOIN consumo     USING (id_conjunto, dia)
JOIN (SELECT DISTINCT id_conjunto, nome_conjunto, municipio
      FROM ${catalogo}.${schema_silver}.unidades_consumidoras) u USING (id_conjunto)
LEFT JOIN (SELECT id_conjunto, count(*) AS ucs_prioridade_alta
           FROM ${catalogo}.${schema_gold}.prioridade_inspecao_uc
           WHERE prioridade_inspecao = 'alta'
           GROUP BY id_conjunto) p USING (id_conjunto);
