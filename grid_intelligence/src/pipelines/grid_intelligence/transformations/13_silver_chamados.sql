-- Silver de texto, rota deterministica: regex e CASE, nenhuma chamada a modelo.
-- Mesma entrada, mesma saida, sempre. O que esta rota NAO pega:
--   * ironia e negacao: "que otimo, mais um dia sem luz" nao vira negativo pela ironia
--   * sinonimo fora da lista: "ta tudo escuro" pega, "fiquei no breu" nao
--   * motivo composto: falta de energia E conta alta recebem um rotulo so
--   * nome escrito diferente da coluna (apelido): o texto passa identificado. Este e o
--     mais serio, porque e risco de LGPD e nao de qualidade.

-- RN-09: anonimizar ANTES de qualquer analise. O nome sai primeiro, pela coluna do proprio
-- registro (nome nao tem formato que regex pegue). CPF e telefone tem padrao fixo.
-- A chave da UC fica: identifica a unidade, nao a pessoa.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_silver}.chamados_anonimizados
-- abertura chega sem fuso (TIMESTAMP_NTZ): o Delta exige habilitar o tipo
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  c.id_chamado,
  c.id_uc,
  u.id_cliente,
  u.id_conjunto,
  u.nome_conjunto,
  u.bairro,
  u.classe_consumo,
  c.abertura,
  to_date(c.abertura) AS data_chamado,
  hour(c.abertura)    AS hora_chamado,
  c.canal,
  c.duracao_segundos,
  regexp_replace(
    regexp_replace(
      replace(c.transcricao, c.nome_solicitante, '[MASCARADO]'),
      '[0-9]{3}\\.[0-9]{3}\\.[0-9]{3}-[0-9]{2}',            -- CPF formatado
      '[MASCARADO]'),
    '\\([0-9]{2}\\)\\s*9?[0-9]{4}-?[0-9]{4}',               -- telefone com DDD
    '[MASCARADO]') AS transcricao_anonimizada,
  'regras_de_texto' AS anonimizado_por
FROM ${catalogo}.${schema_bronze}.chamados c
JOIN ${catalogo}.${schema_silver}.unidades_consumidoras u USING (id_uc);


-- Enriquecimento le SOMENTE o texto anonimizado.
CREATE OR REFRESH MATERIALIZED VIEW ${catalogo}.${schema_silver}.chamados_enriquecidos
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  *,
  -- "obrigado" fecha quase toda ligacao, entao nao serve como sinal positivo
  CASE
    WHEN transcricao_anonimizada RLIKE '(?i)absurdo|abuso|ninguem apareceu|ninguem me da|nao e normal|terceira vez|perdi comida|queimou|ouvidoria'
      THEN 'negative'
    WHEN transcricao_anonimizada RLIKE '(?i)queria agradecer|resolveram'
      THEN 'positive'
    ELSE 'neutral'
  END AS sentimento,
  -- A ordem do CASE e a regra de negocio: o primeiro que casa vence.
  CASE
    -- risco a saude vem ANTES de religacao comum: e a mesma frase
    -- com uma pessoa em risco no meio
    WHEN transcricao_anonimizada RLIKE '(?i)dialise|oxigenio|remedio na geladeira|crianca pequena'
      THEN 'religacao_urgente'
    WHEN transcricao_anonimizada RLIKE '(?i)escuro|sem energia|apagou|falta de energia|sem luz|cai a luz|retorno da energia'
      THEN 'falta_energia'
    -- poste antes de oscilacao: "rede de baixa tensao" casaria com "tensao"
    WHEN transcricao_anonimizada RLIKE '(?i)poste|galho|inclinado|faisca|lampada do .* da minha rua'
      THEN 'poste_avariado'
    WHEN transcricao_anonimizada RLIKE '(?i)piscando|oscila|queimou|a tensao|chuveiro'
      THEN 'oscilacao_tensao'
    WHEN transcricao_anonimizada RLIKE '(?i)releitura|estimativa|nao bate'
      THEN 'erro_leitura'
    WHEN transcricao_anonimizada RLIKE '(?i)conta veio|dobro|fatura subiu|trezentos reais|revisar essa conta'
      THEN 'fatura_alta'
    WHEN transcricao_anonimizada RLIKE '(?i)religacao|religar|paguei'
      THEN 'religacao'
    ELSE 'duvida_cadastral'
  END AS motivo,
  nullif(regexp_extract(transcricao_anonimizada,
    '(?i)(transformador|chave fusivel|rede de baixa tensao|ramal de ligacao|cabo de entrada|disjuntor|medidor|poste)', 1),
    '') AS equipamento_citado,
  transcricao_anonimizada RLIKE '(?i)oxigenio|dialise|remedio|crianca|hospital|faisca|incendio|idoso' AS risco_a_saude,
  CASE
    WHEN risco_a_saude THEN 'alta'
    WHEN motivo IN ('falta_energia', 'religacao_urgente', 'poste_avariado') THEN 'media'
    ELSE 'baixa'
  END AS urgencia,
  transcricao_anonimizada RLIKE '(?i)ouvidoria|aneel|procon|processo' AS ameacou_ouvidoria,
  'regras_de_texto' AS enriquecido_por
FROM ${catalogo}.${schema_silver}.chamados_anonimizados;
