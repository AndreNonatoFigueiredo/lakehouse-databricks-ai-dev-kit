# Grid Intelligence

Plataforma de dados e IA da Luz do Vale Distribuidora S.A. no Databricks, empacotada como
Declarative Automation Bundle. O contexto de negócio e as regras estão em [.llm/prd.md](.llm/prd.md).

| Target | Catálogo | Uso |
|---|---|---|
| `dev` | `grid_dev` | desenvolvimento |
| `prod` | `grid_intelligence` | ambiente final |

Schemas em ambos: `raw` (com o volume `landing`), `bronze`, `silver`, `gold`.

## O que o bundle cria

| Recurso | Nome no workspace | O que faz |
|---|---|---|
| Pipeline | `grid_intelligence` | Lakeflow Declarative Pipeline serverless: bronze, silver e gold a partir de `src/pipelines/grid_intelligence/transformations/` |
| Job | `grid_intelligence_job` | Orquestra o pipeline e, depois dele, duas tasks de SQL: a máscara de dado pessoal (RN-10) e a metric view de DEC/FEC (RN-04) |
| Dashboard | `Grid Intelligence - Operacao e perdas` | Painel AI/BI sobre a gold, em duas páginas: operação do dia e perdas não técnicas e clientes. O DEC vem da metric view. JSON em `src/dashboards/` |

O pipeline e o job são coisas diferentes: o pipeline só materializa tabelas. A máscara e a
metric view não são datasets do pipeline, por isso vivem em tasks do job. **Rode sempre o job**,
não o pipeline sozinho: um full refresh do pipeline derruba a máscara, e é o job que a reaplica.

## Setup

Todo comando usa o perfil `grid_intelligence`. Os passos 1 e 2 ficam fora do bundle e são
feitos uma vez por workspace.

### 1. Catálogos

O catálogo é recurso de conta: o bundle não o cria. Crie por SQL (com Default Storage,
`databricks catalogs create` falha pedindo `storage_root`):

```bash
databricks experimental aitools tools query --profile grid_intelligence \
  "CREATE CATALOG IF NOT EXISTS grid_dev COMMENT 'Catalogo de desenvolvimento da Grid Intelligence'"

databricks experimental aitools tools query --profile grid_intelligence \
  "CREATE CATALOG IF NOT EXISTS grid_intelligence COMMENT 'Catalogo de producao da Grid Intelligence'"
```

Conceda permissão ao seu usuário (repita para `grid_intelligence`):

```bash
databricks grants update CATALOG grid_dev \
  --json '{"changes":[{"principal":"SEU-EMAIL","add":["ALL_PRIVILEGES"]}]}' \
  --profile grid_intelligence
```

### 2. Service principal do pipeline

**Por que existe.** A RN-10 põe uma column mask em `bronze.chamados`: quem não é do grupo
`atendimento` lê `[RESTRITO]`. Só que o pipeline também lê essa tabela para anonimizar as
transcrições na silver (RN-09). Se ele rodasse como o seu usuário, leria `[RESTRITO]` e a silver
perderia todo o texto. Por isso o pipeline roda como um service principal, e a máscara libera
essa identidade além do grupo `atendimento`. Você continua vendo `[RESTRITO]`.

**a) Criar o service principal** e anotar o `applicationId` que volta:

```bash
databricks service-principals create --display-name grid-intelligence-pipeline \
  --profile grid_intelligence
```

**b) Dar a ele acesso aos dois catálogos** (repita para `grid_intelligence`):

```bash
databricks grants update CATALOG grid_dev \
  --json '{"changes":[{"principal":"APPLICATION-ID","add":["ALL_PRIVILEGES"]}]}' \
  --profile grid_intelligence
```

**c) Dar ao seu usuário o papel `Use` sobre o service principal.** Sem isso o deploy falha com
`must have 'servicePrincipal.user' role on the service principal`. Ter `Manage` não basta.
Pela interface:

> Configurações → Administrador do workspace → Identidade e acesso → Entidades de serviço
> (Gerenciar) → `grid-intelligence-pipeline` → aba Permissões → Conceder acesso →
> seu usuário com a permissão **Use** → Salvar.

A mudança pode levar alguns minutos para valer.

**d) Apontar o bundle para ele**, na variável `pipeline_run_as` do [databricks.yml](databricks.yml):

```yaml
pipeline_run_as:
  default: APPLICATION-ID
```

O resto é declarado no bundle, sem passo manual:
- **Pipeline:** roda como o service principal (`run_as`).
- **Pasta do deploy:** o service principal recebe permissão de leitura nela (`permissions`, nível
  `CAN_VIEW`). Sem isso o pipeline falha com `NO_TABLES_IN_PIPELINE`, porque não enxerga os
  arquivos SQL.
- **Máscara:** o job passa o id do service principal para a função, pelo parâmetro
  `leitor_pipeline`.

### 3. Deploy

```bash
databricks bundle validate --strict --profile grid_intelligence
databricks bundle deploy -t dev --profile grid_intelligence
```

### 4. Dados

O dataset sintético (material do curso da Jornada de Dados) fica fora do Git, como anexo da
[release v1.0-dataset](https://github.com/AndreNonatoFigueiredo/lakehouse-databricks-ai-dev-kit/releases/tag/v1.0-dataset):
um `landing.zip` com uma pasta por base e um Parquet em cada uma.

```bash
curl -L -o landing.zip https://github.com/AndreNonatoFigueiredo/lakehouse-databricks-ai-dev-kit/releases/download/v1.0-dataset/landing.zip
unzip landing.zip
databricks fs cp -r landing dbfs:/Volumes/grid_dev/raw/landing \
  --overwrite --profile grid_intelligence
```

### 5. Rodar

```bash
databricks bundle run grid_intelligence_job -t dev --profile grid_intelligence
```

Depois de **regerar o dataset**, rode o pipeline com full refresh e depois o job, para
reaplicar a máscara. As streaming tables da bronze são append-only, e sem full refresh as linhas
dobram:

```bash
databricks bundle run grid_intelligence -t dev --full-refresh-all --profile grid_intelligence
databricks bundle run grid_intelligence_job -t dev --profile grid_intelligence
```

### 6. Copiloto de operações (Genie space)

Genie space ainda não é recurso de bundle. A definição fica versionada em
[src/genie/copiloto_operacoes.json](src/genie/copiloto_operacoes.json), com `${catalogo}` como
marcador, e o script troca o marcador, cria o space ou atualiza o que tiver o mesmo título:

```bash
python src/genie/aplicar_genie.py --catalogo grid_dev --warehouse 3cbd134387a57bb9
```

Para mudar o comportamento do agente, edite as instruções no JSON e rode o script de novo. Não
edite pela interface, porque a mudança se perde no próximo `aplicar`. O agente lê só a gold
(RN-13): a metric view de continuidade, `painel_operacional_dia`, `prioridade_inspecao_uc` e
`saude_cliente`.

## Recomeçar do zero

> **⚠️ DESTRUTIVO.** `CASCADE` remove schemas, tabelas, volumes e os arquivos dentro deles, e
> **não pede confirmação**. Não há como desfazer.

```bash
databricks experimental aitools tools query --profile grid_intelligence \
  "DROP CATALOG IF EXISTS grid_dev CASCADE"
```

Depois:
1. Recrie o catálogo.
2. Refaça os grants, para o seu usuário **e** para o service principal (passo 2b).
3. Rode o deploy e suba os dados de novo.

O service principal e o papel `Use` não são afetados, porque pertencem ao workspace e não ao
catálogo.
