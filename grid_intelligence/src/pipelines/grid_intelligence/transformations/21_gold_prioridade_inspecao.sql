-- RN-06: dois eixos. A UC caiu contra o proprio baseline E a vizinhanca ficou estavel.
-- RN-07: a saida e prioridade de inspecao, nunca acusacao sobre o consumidor.
-- RN-08: regra explicavel, sem modelo treinado. Cada linha mostra a conta que a sustenta.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_gold}.prioridade_inspecao_uc (
  id_uc                       COMMENT 'Unidade consumidora (ponto de entrega de energia), nao o cliente',
  id_conjunto                 COMMENT 'Codigo do conjunto eletrico da UC',
  nome_conjunto               COMMENT 'Nome do conjunto eletrico da UC',
  bairro                      COMMENT 'Bairro da UC',
  classe_consumo              COMMENT 'Classe de consumo da UC (residencial, comercial, industrial, rural, poder_publico)',
  caiu_contra_si              COMMENT 'Eixo 1. O consumo recente caiu alem do limiar contra os 90 dias anteriores da propria UC',
  vizinhanca_estavel          COMMENT 'Eixo 2. O consumo do conjunto ficou dentro da faixa de estabilidade no mesmo periodo',
  atende_os_dois_eixos        COMMENT 'Verdadeiro quando os dois eixos acontecem juntos',
  sinal_violacao_recente      COMMENT 'O medidor registrou sinal de violacao nos ultimos 30 dias',
  prioridade_inspecao         COMMENT 'Quanto a UC merece visita tecnica primeiro. alta, media ou baixa. E prioridade de visita, nao conclusao sobre o consumidor',
  variacao_da_uc              COMMENT 'Variacao percentual do consumo medio da UC, ultimos 30 dias contra os 90 dias anteriores',
  variacao_do_conjunto        COMMENT 'Variacao percentual do consumo medio do conjunto nas mesmas janelas',
  consumo_medio_baseline_kwh  COMMENT 'Consumo medio diario da UC nos 90 dias anteriores, em kWh',
  consumo_medio_recente_kwh   COMMENT 'Consumo medio diario da UC nos ultimos 30 dias, em kWh',
  dias_no_baseline            COMMENT 'Dias com leitura valida no baseline. Quanto mais, mais solida a evidencia',
  dias_no_periodo_recente     COMMENT 'Dias com leitura valida nos ultimos 30 dias',
  motivo_observado            COMMENT 'O que foi visto no dado, em linguagem de negocio, para o inspetor ler antes da visita'
)
COMMENT 'Lista de unidades consumidoras candidatas a visita tecnica, com prioridade alta, media ou baixa. A queda de consumo pode ser mudanca de morador, imovel desocupado, defeito ou erro de leitura do medidor. A lista indica onde olhar primeiro, nunca o que aconteceu.'
AS SELECT
  id_uc,
  id_conjunto,
  nome_conjunto,
  bairro,
  classe_consumo,
  variacao_pct_uc <= ${limiar_queda_uc_pct}                      AS caiu_contra_si,
  abs(variacao_pct_conjunto) <= ${faixa_estabilidade_conjunto_pct} AS vizinhanca_estavel,
  caiu_contra_si AND vizinhanca_estavel                          AS atende_os_dois_eixos,
  sinal_violacao_recente,
  CASE
    WHEN atende_os_dois_eixos AND sinal_violacao_recente THEN 'alta'
    WHEN atende_os_dois_eixos                            THEN 'media'
    WHEN sinal_violacao_recente AND NOT caiu_contra_si   THEN 'media'
    ELSE 'baixa'  -- caiu junto com a vizinhanca: evento de rede, nao caso individual
  END AS prioridade_inspecao,
  variacao_pct_uc       AS variacao_da_uc,
  variacao_pct_conjunto AS variacao_do_conjunto,
  round(consumo_medio_baseline_kwh, 2) AS consumo_medio_baseline_kwh,
  round(consumo_medio_recente_kwh, 2)  AS consumo_medio_recente_kwh,
  dias_no_baseline,
  dias_no_periodo_recente,
  CASE
    WHEN atende_os_dois_eixos AND sinal_violacao_recente
      THEN format_string('Consumo caiu %.1f%% contra a propria media enquanto o conjunto variou %.1f%%, e o medidor registrou sinal de violacao', -variacao_pct_uc, variacao_pct_conjunto)
    WHEN atende_os_dois_eixos
      THEN format_string('Consumo caiu %.1f%% contra a propria media enquanto o conjunto variou %.1f%%, sem sinal fisico no medidor', -variacao_pct_uc, variacao_pct_conjunto)
    WHEN sinal_violacao_recente AND NOT caiu_contra_si
      THEN format_string('Medidor registrou sinal de violacao, sem queda relevante de consumo (variacao de %.1f%%)', variacao_pct_uc)
    ELSE format_string('Consumo caiu %.1f%% junto com o conjunto (%.1f%%), o que indica evento de rede', -variacao_pct_uc, variacao_pct_conjunto)
  END AS motivo_observado
FROM ${catalogo}.${schema_silver}.baseline_consumo
WHERE variacao_pct_uc <= ${limiar_queda_uc_pct}
   OR sinal_violacao_recente;
