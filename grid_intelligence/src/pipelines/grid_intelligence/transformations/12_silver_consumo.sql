-- Materialized view: deduplicar e calcular janela exigem ver todas as linhas, e isso e batch.

CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_silver}.consumo_diario
AS SELECT
  c.id_uc,
  c.data,
  c.consumo_kwh,
  c.horas_com_leitura,
  c.sinal_violacao_medidor,
  u.id_conjunto,
  u.nome_conjunto,
  u.bairro,
  u.classe_consumo
FROM ${catalogo}.${schema_bronze}.consumo_diario c
JOIN ${catalogo}.${schema_silver}.unidades_consumidoras u USING (id_uc)
WHERE c.consumo_kwh IS NOT NULL   -- medidor sem comunicar no ciclo
  AND c.consumo_kwh >= 0          -- erro de sinal no registrador
  -- Limite fisico da ligacao, em kWh/dia, definido por quem recebe a telemetria.
  AND c.consumo_kwh <= CASE u.classe_consumo
                         WHEN 'residencial'   THEN 170
                         WHEN 'rural'         THEN 450
                         WHEN 'comercial'     THEN 1100
                         WHEN 'poder_publico' THEN 1250
                         WHEN 'industrial'    THEN 13000
                       END
-- o concentrador reenvia leituras: fica a mais recente de cada (UC, dia)
QUALIFY row_number() OVER (PARTITION BY c.id_uc, c.data ORDER BY c.ingerido_em DESC) = 1;


-- Baseline sobre serie que cresce 30% ao ano precisa de janela comparavel: os 90 dias
-- imediatamente anteriores, e nao todo o historico (que acusaria alta em toda UC).
-- A ancora e o ultimo dia do dataset, nunca current_date().
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_silver}.baseline_consumo
AS WITH janelas AS (
  SELECT
    c.*,
    CASE WHEN c.data > date_sub(m.ultimo_dia, 30) THEN 'recente' ELSE 'baseline' END AS janela
  FROM ${catalogo}.${schema_silver}.consumo_diario c
  CROSS JOIN (SELECT max(data) AS ultimo_dia FROM ${catalogo}.${schema_silver}.consumo_diario) m
  WHERE c.data > date_sub(m.ultimo_dia, 120)
),
conjunto AS (
  SELECT
    id_conjunto,
    avg(consumo_kwh) FILTER (WHERE janela = 'baseline') AS consumo_medio_baseline_conjunto_kwh,
    avg(consumo_kwh) FILTER (WHERE janela = 'recente')  AS consumo_medio_recente_conjunto_kwh,
    round(100 * (consumo_medio_recente_conjunto_kwh / consumo_medio_baseline_conjunto_kwh - 1), 1) AS variacao_pct_conjunto
  FROM janelas
  GROUP BY id_conjunto
)
SELECT
  j.id_uc,
  j.id_conjunto,
  j.nome_conjunto,
  j.bairro,
  j.classe_consumo,
  avg(j.consumo_kwh) FILTER (WHERE j.janela = 'baseline') AS consumo_medio_baseline_kwh,
  avg(j.consumo_kwh) FILTER (WHERE j.janela = 'recente')  AS consumo_medio_recente_kwh,
  count_if(j.janela = 'baseline')                         AS dias_no_baseline,
  count_if(j.janela = 'recente')                          AS dias_no_periodo_recente,
  round(100 * (consumo_medio_recente_kwh / consumo_medio_baseline_kwh - 1), 1) AS variacao_pct_uc,
  bool_or(j.sinal_violacao_medidor AND j.janela = 'recente') AS sinal_violacao_recente,
  k.consumo_medio_baseline_conjunto_kwh,
  k.consumo_medio_recente_conjunto_kwh,
  k.variacao_pct_conjunto
FROM janelas j
JOIN conjunto k USING (id_conjunto)
-- GROUP BY explicito: GROUP BY ALL nao aceita as variacoes calculadas por alias acima
GROUP BY j.id_uc, j.id_conjunto, j.nome_conjunto, j.bairro, j.classe_consumo,
         k.consumo_medio_baseline_conjunto_kwh, k.consumo_medio_recente_conjunto_kwh,
         k.variacao_pct_conjunto;
