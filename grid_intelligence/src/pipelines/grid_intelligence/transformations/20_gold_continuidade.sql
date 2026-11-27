-- Insumos aditivos de DEC e FEC por conjunto e mes. A tabela NAO tem coluna de DEC:
-- a definicao vive so na metric view (RN-04), para nao existirem duas formulas.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_gold}.continuidade_conjunto_mes (
  id_conjunto                  COMMENT 'Codigo do conjunto eletrico, a regiao usada pela ANEEL para apurar os indicadores',
  nome_conjunto                COMMENT 'Nome do conjunto eletrico',
  municipio                    COMMENT 'Municipio do conjunto',
  mes_apuracao                 COMMENT 'Mes de apuracao dos indicadores (primeiro dia do mes)',
  total_ucs                    COMMENT 'Total de unidades consumidoras do conjunto. Denominador de DEC e FEC',
  uc_horas_interrompidas       COMMENT 'Soma de horas sem energia multiplicadas pelas UCs atingidas. Numerador do DEC',
  uc_interrupcoes              COMMENT 'Soma de UCs atingidas por interrupcao. Numerador do FEC',
  qtd_interrupcoes             COMMENT 'Quantidade de interrupcoes de 3 minutos ou mais no mes',
  qtd_interrupcoes_climaticas  COMMENT 'Interrupcoes causadas por chuva, vento ou descarga atmosferica',
  qtd_interrupcoes_programadas COMMENT 'Interrupcoes de manutencao com aviso previo ao consumidor',
  maior_duracao_horas          COMMENT 'Duracao, em horas, da pior interrupcao do mes'
)
COMMENT 'Insumos mensais de continuidade do fornecimento por conjunto eletrico. So considera interrupcoes de 3 minutos ou mais. Para DEC e FEC use a metric view continuidade_metricas, que guarda a definicao oficial.'
AS SELECT
  i.id_conjunto,
  u.nome_conjunto,
  u.municipio,
  i.mes_apuracao,
  u.total_ucs,
  sum(i.uc_horas_interrompidas)         AS uc_horas_interrompidas,
  sum(i.qtd_ucs_afetadas)               AS uc_interrupcoes,
  count(*)                              AS qtd_interrupcoes,
  count_if(i.causa_climatica)           AS qtd_interrupcoes_climaticas,
  count_if(i.tipo = 'programada')       AS qtd_interrupcoes_programadas,
  max(i.duracao_horas)                  AS maior_duracao_horas
FROM ${catalogo}.${schema_silver}.interrupcoes_validas i
JOIN (
  SELECT id_conjunto, nome_conjunto, municipio, count(*) AS total_ucs
  FROM ${catalogo}.${schema_silver}.unidades_consumidoras
  GROUP BY ALL
) u USING (id_conjunto)
GROUP BY ALL;
