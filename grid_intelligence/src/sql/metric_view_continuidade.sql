-- RN-04: a UNICA definicao de DEC e FEC do sistema. Dashboard, agente e relatorio leem daqui.
--
-- Tres armadilhas:
-- 1. O YAML fica dentro de $$...$$ e nao passa por substituicao de parametro. Por isso o
--    catalogo e o schema sao posicionados antes, com USE, e o YAML usa nomes simples.
-- 2. Nenhum ponto e virgula dentro do bloco $$...$$, nem em comment. O executor de SQL
--    divide o arquivo pelo ; sem entender o literal $$ e corta o CREATE VIEW ao meio.
-- 3. Ao agregar varios meses, total_ucs se repete uma vez por mes. DEC (media mensal) e
--    DEC Acumulado (total do periodo) tem formulas diferentes. Num mes so coincidem.

USE CATALOG IDENTIFIER(:catalogo);
USE SCHEMA IDENTIFIER(:schema_gold);

CREATE OR REPLACE VIEW continuidade_metricas
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: "Indicadores oficiais de continuidade do fornecimento (DEC e FEC) por conjunto eletrico e mes. So considera interrupcoes de 3 minutos ou mais. Use MEASURE() para consultar."
source: continuidade_conjunto_mes

dimensions:
  - name: Conjunto
    expr: nome_conjunto
    comment: "Nome do conjunto eletrico, a regiao usada pela ANEEL para apurar os indicadores"
    synonyms: ["regiao", "area", "conjunto eletrico", "localidade"]
  - name: Codigo do Conjunto
    expr: id_conjunto
    comment: "Codigo do conjunto eletrico, por exemplo CPQ-01"
    synonyms: ["id do conjunto", "codigo da regiao"]
  - name: Municipio
    expr: municipio
    comment: "Municipio do conjunto eletrico"
    synonyms: ["cidade"]
  - name: Mes
    expr: mes_apuracao
    comment: "Mes de apuracao dos indicadores, no primeiro dia do mes"
    synonyms: ["mes de apuracao", "periodo", "competencia"]

measures:
  - name: DEC
    expr: SUM(uc_horas_interrompidas) / SUM(total_ucs)
    comment: "Duracao Equivalente de Interrupcao por UC. Horas, em media por mes, que cada unidade consumidora do conjunto ficou sem energia"
    synonyms: ["horas sem luz", "duracao das interrupcoes", "tempo sem energia", "duracao equivalente"]
    format:
      type: number
      decimal_places: {type: exact, places: 2}
  - name: FEC
    expr: SUM(uc_interrupcoes) / SUM(total_ucs)
    comment: "Frequencia Equivalente de Interrupcao por UC. Vezes, em media por mes, que cada unidade consumidora do conjunto ficou sem energia"
    synonyms: ["quantas vezes faltou luz", "frequencia das interrupcoes", "frequencia equivalente"]
    format:
      type: number
      decimal_places: {type: exact, places: 2}
  - name: DEC Acumulado
    expr: SUM(uc_horas_interrompidas) / (SUM(total_ucs) / COUNT(DISTINCT mes_apuracao))
    comment: "DEC somado no periodo consultado. Total de horas sem energia por UC no periodo, e nao a media mensal"
    synonyms: ["DEC do periodo", "DEC anual", "DEC total", "horas sem luz no ano"]
    format:
      type: number
      decimal_places: {type: exact, places: 2}
  - name: Interrupcoes
    expr: SUM(qtd_interrupcoes)
    comment: "Quantidade de interrupcoes de 3 minutos ou mais"
    synonyms: ["eventos", "quedas de energia", "numero de interrupcoes"]
    format:
      type: number
      decimal_places: {type: exact, places: 0}
  - name: Interrupcoes Climaticas
    expr: SUM(qtd_interrupcoes_climaticas)
    comment: "Interrupcoes causadas por chuva, vento ou descarga atmosferica"
    synonyms: ["interrupcoes por chuva", "interrupcoes por temporal"]
    format:
      type: number
      decimal_places: {type: exact, places: 0}
  - name: Proporcao Climatica
    expr: SUM(qtd_interrupcoes_climaticas) / NULLIF(SUM(qtd_interrupcoes), 0)
    comment: "Fracao das interrupcoes que teve causa climatica"
    synonyms: ["percentual climatico", "parcela por clima"]
    format:
      type: percentage
      decimal_places: {type: exact, places: 1}
  - name: Interrupcoes Programadas
    expr: SUM(qtd_interrupcoes_programadas)
    comment: "Interrupcoes de manutencao com aviso previo, que tem tratamento regulatorio diferente"
    synonyms: ["manutencoes programadas", "desligamentos programados"]
    format:
      type: number
      decimal_places: {type: exact, places: 0}
  - name: Horas UC Interrompidas
    expr: SUM(uc_horas_interrompidas)
    comment: "Soma de horas sem energia multiplicadas pelas UCs atingidas. Numerador do DEC"
    synonyms: ["horas-UC", "horas cliente interrompidas"]
    format:
      type: number
      decimal_places: {type: exact, places: 1}
  - name: Maior Interrupcao
    expr: MAX(maior_duracao_horas)
    comment: "Duracao, em horas, da pior interrupcao do periodo"
    synonyms: ["pior interrupcao", "interrupcao mais longa"]
    format:
      type: number
      decimal_places: {type: exact, places: 2}
  - name: Total de UCs
    expr: SUM(total_ucs) / COUNT(DISTINCT mes_apuracao)
    comment: "Total de unidades consumidoras atendidas. Base de calculo de DEC e FEC"
    synonyms: ["unidades consumidoras", "base de clientes", "numero de UCs"]
    format:
      type: number
      decimal_places: {type: exact, places: 0}
$$;
