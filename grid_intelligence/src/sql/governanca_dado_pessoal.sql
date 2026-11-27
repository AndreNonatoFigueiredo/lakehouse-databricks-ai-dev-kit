-- RN-10: o texto original identificado fica com acesso restrito na leitura.
-- Quem e do grupo atendimento ve o valor (precisa do telefone para retornar a ligacao),
-- todo o resto ve [RESTRITO].
--
-- A excecao e a identidade que roda o pipeline (um service principal): a silver precisa
-- ler o original para anonimizar. Sem ela, o pipeline leria [RESTRITO] e a silver perderia
-- todo o texto. O id chega por parametro, por isso a funcao e montada com EXECUTE IMMEDIATE.
--
-- LIMITACAO: bronze.chamados e materializada pelo pipeline. Um full refresh recria a
-- tabela e derruba a mascara. Por isso este arquivo roda como task do job, DEPOIS do
-- pipeline, a cada execucao.

USE CATALOG IDENTIFIER(:catalogo);
USE SCHEMA IDENTIFIER(:schema_bronze);

EXECUTE IMMEDIATE
  "CREATE OR REPLACE FUNCTION mascara_dado_pessoal(valor STRING) RETURNS STRING RETURN "
  || "CASE WHEN is_account_group_member('atendimento') OR current_user() = '"
  || :leitor_pipeline || "' THEN valor ELSE '[RESTRITO]' END";

ALTER TABLE chamados ALTER COLUMN nome_solicitante     SET MASK mascara_dado_pessoal;
ALTER TABLE chamados ALTER COLUMN telefone_solicitante SET MASK mascara_dado_pessoal;
ALTER TABLE chamados ALTER COLUMN transcricao          SET MASK mascara_dado_pessoal;
