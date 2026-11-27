-- RN-01: so interrupcoes de 3 minutos ou mais entram na apuracao de DEC e FEC.
-- Este e o unico lugar onde o corte acontece. Dashboard, agente e relatorio leem daqui.
CREATE OR REFRESH STREAMING TABLE ${catalogo}.${schema_silver}.interrupcoes_validas
-- ingerido_em e inicio/fim chegam sem fuso (TIMESTAMP_NTZ): o Delta exige habilitar o tipo
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  *,
  to_date(inicio)                              AS data_evento,
  trunc(inicio, 'MM')                          AS mes_apuracao,
  duracao_minutos / 60.0                       AS duracao_horas,
  -- numerador do DEC no grao do evento: aditivo, soma certo em qualquer recorte
  duracao_minutos / 60.0 * qtd_ucs_afetadas    AS uc_horas_interrompidas,
  causa = 'climatica'                          AS causa_climatica
FROM STREAM(${catalogo}.${schema_bronze}.interrupcoes)
-- Abaixo do limiar e o religador atuando: desarma e religa sozinho em segundos.
-- A luz pisca, mas nao e falta de energia. Os eventos curtos seguem na bronze.
WHERE duracao_minutos >= ${duracao_minima_interrupcao_min};
