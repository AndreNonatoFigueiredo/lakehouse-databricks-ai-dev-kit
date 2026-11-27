# Grid Intelligence

Plataforma de dados e IA da Luz do Vale Distribuidora S.A. no Databricks, empacotada como
Declarative Automation Bundle. O contexto de negócio e as regras estão em [.llm/prd.md](.llm/prd.md).

| Target | Catálogo | Uso |
|---|---|---|
| `dev` | `grid_dev` | desenvolvimento |
| `prod` | `grid_intelligence` | ambiente final |

Schemas em ambos: `raw` (com o volume `landing`), `bronze`, `silver`, `gold`.

## Setup

Todo comando usa o perfil `grid_intelligence`.

### 1. Catálogos (fora do bundle)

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

### 2. Schemas e volume (bundle)

```bash
databricks bundle validate --profile grid_intelligence
databricks bundle deploy -t dev --profile grid_intelligence
```

### 3. Dados

Uma pasta por base, com um Parquet dentro, a partir da pasta local `landing/`:

```bash
databricks fs cp -r landing dbfs:/Volumes/grid_dev/raw/landing \
  --overwrite --profile grid_intelligence
```

### Recomeçar do zero

> **⚠️ DESTRUTIVO.** `CASCADE` remove schemas, tabelas, volumes e os arquivos dentro deles, e
> **não pede confirmação**. Não há como desfazer.

```bash
databricks experimental aitools tools query --profile grid_intelligence \
  "DROP CATALOG IF EXISTS grid_dev CASCADE"
```

Depois, recrie o catálogo, refaça o grant e rode o deploy de novo.
