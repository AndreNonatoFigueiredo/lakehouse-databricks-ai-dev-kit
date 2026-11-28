# Grid Intelligence: an agent-built lakehouse on Databricks

> A full data & AI platform (Lakeflow pipeline, Unity Catalog governance, metric view,
> AI/BI dashboard and a Genie copilot) **designed, deployed and debugged by Claude Code inside
> VS Code**, guided by the **Databricks AI Dev Kit skills**. Everything is code; nothing was
> configured by hand in the UI.

![Databricks](https://img.shields.io/badge/Databricks-Lakeflow%20%7C%20Unity%20Catalog%20%7C%20Genie-FF3621?logo=databricks&logoColor=white)
![Bundles](https://img.shields.io/badge/IaC-Declarative%20Automation%20Bundles-1B3139)
![Claude Code](https://img.shields.io/badge/Built%20by-Claude%20Code-D97757?logo=anthropic&logoColor=white)
![AI Dev Kit](https://img.shields.io/badge/Guided%20by-Databricks%20AI%20Dev%20Kit-FF3621)
![VS Code](https://img.shields.io/badge/IDE-VS%20Code-007ACC?logo=visualstudiocode&logoColor=white)
![Serverless](https://img.shields.io/badge/Compute-Serverless-00A972)

---

## What this repo demonstrates

| | |
|---|---|
| **Agentic data engineering** | A coding agent (Claude Code) built a production-shaped Databricks platform from a PRD and 8 sequential prompts: it explored data, wrote SQL, deployed, ran, measured against acceptance criteria and fixed its own failures |
| **Skills as guardrails** | The Databricks AI Dev Kit skills gave the agent the current, correct contract for fast-moving products (metric-view YAML, dashboard JSON widget versions, Genie `serialized_space`) instead of trial and error |
| **Everything as code** | One Declarative Automation Bundle deploys schemas, volume, pipeline, job and dashboard. The Genie space is a versioned JSON applied by script |
| **Governed semantics for AI** | A Unity Catalog **metric view** is the single definition of the KPIs, and both the dashboard and the LLM agent are forced through `MEASURE()` |
| **Responsible AI in a regulated domain** | A column mask, a service-principal identity, anonymization before analysis, and an agent that refuses an accusatory framing, verified through the Conversation API |
| **An honest debugging log** | Seven real failures (Delta features, SQL analyzer limits, a column mask that broke its own pipeline, a dashboard axis) and how each was fixed |

**Numbers:** ~5.9M rows through bronze → silver → gold in **~1 minute** on serverless ·
**4 gold tables + 1 metric view** · **2-page dashboard** · **Genie agent: 5/5 sample questions +
adversarial test passing** · **0 catalog names hard-coded** across SQL, dashboard and agent.

---

## Credits

This project was built following the **Databricks course by
[Jornada de Dados](https://suajornadadedados.com.br/)**. The use case, the PRD and business
rules, the synthetic dataset (published as
[release v1.0-dataset](https://github.com/AndreNonatoFigueiredo/lakehouse-databricks-ai-dev-kit/releases/tag/v1.0-dataset))
and the eight build prompts in [`grid_intelligence/prompts/`](grid_intelligence/prompts/) come
from the course material.

The implementation in this repository, the engineering decisions, the debugging log and the
Genie evaluation are the result of running that roadmap end to end with Claude Code and the
Databricks AI Dev Kit.

---

## Table of contents

1. [Context in one paragraph](#1-context-in-one-paragraph)
2. [Stack](#2-stack)
3. [Architecture](#3-architecture)
4. [How it was built: Claude Code + Databricks AI Dev Kit](#4-how-it-was-built-claude-code--databricks-ai-dev-kit)
5. [Engineering deep dives](#5-engineering-deep-dives)
6. [The AI layer: a Genie copilot that is tested, not trusted](#6-the-ai-layer-a-genie-copilot-that-is-tested-not-trusted)
7. [Debugging log: what broke and how it was fixed](#7-debugging-log-what-broke-and-how-it-was-fixed)
8. [Results](#8-results)
9. [Repository layout](#9-repository-layout)
10. [Run it](#10-run-it)
11. [Roadmap](#11-roadmap)

---

## 1. Context in one paragraph

The use case is a fictional Brazilian power distributor (*Luz do Vale*) regulated by ANEEL:
4,000 consumer units in 6 regulatory areas, four years of synthetic data (5.85M daily meter
readings, 1,383 grid events, 2,801 transcribed customer calls) seeded with deliberate defects.
The platform answers four questions: *are we within the regulatory outage limits (DEC/FEC)?*,
*which consumer units deserve a field inspection first?*, *which customers are heading to a
formal complaint?* and *what happened yesterday and what needs action today?* The business
rules behind every design decision are in [`.llm/prd.md`](grid_intelligence/.llm/prd.md).

---

## 2. Stack

| Layer | Databricks feature | Used for |
|---|---|---|
| Storage & governance | **Unity Catalog**: catalogs, schemas, managed volume, column masks, grants | Environment isolation by catalog, PII protection, lineage |
| Ingestion | **Auto Loader** (`STREAM read_files`) into **streaming tables** | Incremental, schema-faithful bronze |
| Transformation | **Lakeflow Declarative Pipelines** (SQL, serverless) | Streaming tables + materialized views, config-driven rules |
| Semantic layer | **Unity Catalog metric view** (YAML) | One governed definition of DEC/FEC with synonyms for AI |
| Orchestration | **Lakeflow Jobs**: pipeline task + 2 SQL tasks on a SQL warehouse | Pipeline → column mask → metric view |
| BI | **AI/BI (Lakeview) dashboard** + custom **Vega-Lite** widget | Two-page operations dashboard, dual-axis chart |
| GenAI | **Genie space**, tested via the **Conversation API** | Portuguese-speaking operations copilot over gold only |
| Identity | **Service principal** with `run_as` | Pipeline identity allowed through the PII mask |
| IaC | **Declarative Automation Bundles** (`databricks.yml`) | dev/prod targets, variables, permissions, every resource |
| Dev tooling | **Claude Code** in **VS Code** + **Databricks AI Dev Kit** skills + Databricks CLI | The whole build |

---

## 3. Architecture

```mermaid
flowchart LR
    subgraph UC["Unity Catalog · catalog = ${var.catalog}"]
        direction LR
        V[("raw.landing<br/>managed volume<br/>Parquet folders")]

        subgraph PIPE["Lakeflow pipeline · serverless · run_as service principal"]
            B["bronze<br/>4 streaming tables<br/>Auto Loader"]
            S["silver<br/>2 streaming tables<br/>4 materialized views"]
            G["gold<br/>4 materialized views<br/>with business COMMENTs"]
            B --> S --> G
        end

        MV["metric view<br/>continuidade_metricas<br/>(YAML)"]
        MASK{{"column mask<br/>on bronze.chamados"}}
    end

    V --> B
    G --> MV

    subgraph JOB["Lakeflow job"]
        T1["pipeline_task"] --> T2["sql_task: mask"]
        T1 --> T3["sql_task: metric view"]
    end
    T2 -.-> MASK
    T3 -.-> MV

    MV --> DASH["AI/BI dashboard<br/>+ Vega-Lite widget"]
    G --> DASH
    MV --> GENIE["Genie space<br/>versioned JSON"]
    G --> GENIE
```

**Isolation by catalog, not by schema name.** `dev → grid_dev`, `prod → grid_intelligence`.
Schemas are `raw`, `bronze`, `silver` and `gold` on both sides, so the same SQL runs anywhere.
The catalog name exists only in `databricks.yml`. SQL files receive it as `${catalogo}` from the
pipeline configuration, the dashboard through `dataset_catalog`, and the Genie JSON through a
placeholder.

---

## 4. How it was built: Claude Code + Databricks AI Dev Kit

### The setup

- **VS Code** with the **Claude Code** extension as the coding agent;
- the **Databricks AI Dev Kit** installed as agent skills: versioned playbooks the agent loads
  *before* touching a product, with the current API contracts, gotchas and validation steps;
- the **Databricks CLI** (`bundle`, `aitools`, `lakeview`, `genie`, `pipelines`, `jobs`) as the
  agent's hands on the workspace;
- a **PRD** with business rules, and **8 prompts** with explicit acceptance criteria
  ([`prompts/`](grid_intelligence/prompts/)).

### The agent loop, every prompt

```
load skill ─► profile real data (aitools discover-schema / query)
          ─► write SQL / YAML / JSON
          ─► bundle validate --strict ─► bundle deploy ─► run job
          ─► verify acceptance criteria with SQL against the result
          ─► on failure: read the event log / run output, fix, repeat
```

Thresholds were **calibrated from the data, not guessed**. Before writing the "physically
impossible consumption" rule, the agent profiled the ratio of each reading to the unit's average
by consumer class and found injected outliers sitting at ≥10× the mean. Before writing the text
classifier, it extracted every distinct sentence in the 2,801 transcripts. That exposed traps a
naive keyword list would miss: *"rede de baixa **tensão**"* would be misclassified as voltage
oscillation, and *"obrigado"* closes almost every call, so it can't signal positive sentiment.

### Skills used and what each one prevented

| AI Dev Kit skill | What it contributed | Failure it prevented |
|---|---|---|
| `databricks-core` | CLI profile discipline, `aitools` data exploration, deploy workflow | Auto-selecting the wrong workspace profile; guessing column values |
| `databricks-dabs` | Bundle structure, dev/prod targets, variables, permissions, resource references | Hard-coded names; schemas silently prefixed with the user name |
| `databricks-metric-views` | YAML v1.1 spec, `format` blocks, synonyms, `MEASURE()` semantics | `METRIC_VIEW_INVALID_VIEW_DEFINITION` from a `format` block without `type` |
| `databricks-aibi-dashboards` | Widget versions, field/encoding contract, theme, filters, Vega-Lite widget | Widgets that break *silently* with the wrong version; deploying untested queries |
| `databricks-genie-agents` | `serialized_space` schema, create/update flow, Conversation API testing | Payloads rejected for unsorted ids, string-instead-of-array fields, more than one text instruction |

### The prompt sequence

| # | Prompt | Shipped | Verified by |
|---|---|---|---|
| 00 | Setup | PRD, catalogs, schemas, volume, bundle | Deploy creates 4 schemas without user prefix |
| 01 | Bronze | Auto Loader → 4 streaming tables | Row counts = source; 310 sub-3-min events visible |
| 02 | Silver: numbers | Cleansing, 3-min rule, dedup, 90-day baseline | 1,073 valid events; 0 duplicate keys; area drift within ±10% |
| 03 | Silver: text | Regex anonymization, rule-based enrichment, column mask | 0 CPF / 0 phones left; mask returns `[RESTRITO]`; identical output across runs |
| 04 | Gold | 4 business tables + metric view | `sum(qtd_interrupcoes)` = 1,073; DEC ≠ DEC Accumulated over 2+ months |
| 05 | Dashboard | 2-page AI/BI dashboard | Every dataset query executed via CLI before deploy |
| 06 | Agent | Versioned Genie space | 5 questions + adversarial test via the Conversation API |
| 07 | Report & demo | *next* | |

---

## 5. Engineering deep dives

### 5.1 Bronze: ingestion that refuses to clean

```sql
CREATE OR REFRESH STREAMING TABLE ${catalogo}.${schema_bronze}.interrupcoes
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  *,
  _metadata.file_path AS arquivo_origem,       -- lineage: which file
  current_timestamp() AS ingerido_bronze_em    -- lineage: when
FROM STREAM read_files('${volume_landing}/interrupcoes/', format => 'parquet');
```

- `SELECT *` is the rule "ingestion doesn't filter or fix" written as code. Listing columns by
  hand would already be a decision about what's worth keeping;
- it points at the **folder**, not the file, so a partitioned drop later changes nothing;
- timestamps arrive as `TIMESTAMP_NTZ`. Converting them would assume a time zone the data doesn't
  declare, so the table enables the Delta feature instead.

### 5.2 Silver: business rules as configuration

```yaml
# resources/grid_intelligence.pipeline.yml
configuration:
  duracao_minima_interrupcao_min: "3"     # the regulator's threshold, not the engineer's
  limiar_queda_uc_pct: "-30"
  faixa_estabilidade_conjunto_pct: "10"
```

```sql
-- the whole regulatory rule is one readable line
WHERE duracao_minutos >= ${duracao_minima_interrupcao_min}
```

- **Additive measures at event grain**: `uc_horas_interrompidas = duration_h × affected_units` is
  computed per event, so any later aggregation (month, area, year) is a plain `SUM`, not an
  average of averages;
- **Dedup with `QUALIFY`**: `row_number() OVER (PARTITION BY id_uc, data ORDER BY ingerido_em DESC) = 1`;
- **Materialized views where batch is required** (dedup and windows), **streaming tables where
  row-by-row filtering suffices**;
- **Baseline anchored on the data, not the clock**: the last 30 days vs. the 90 days immediately
  before, anchored on `max(data)`. Load grows ~30%/year, so comparing against the full history
  would flag every unit as +50% and break detection. The comparable window keeps every area
  within **+0.1% to +4.3%**.

### 5.3 Text: deterministic NLP over LLM calls

Anonymization chains `replace` with the caller's own registered name (names have no regex shape)
and then regex for CPF and phone numbers. Enrichment is an ordered `CASE`, where **order is the
business rule**:

```sql
CASE
  -- health risk BEFORE plain reconnection: same sentence, a person at risk in the middle
  WHEN txt RLIKE '(?i)dialise|oxigenio|remedio na geladeira|crianca pequena' THEN 'religacao_urgente'
  WHEN txt RLIKE '(?i)escuro|sem energia|apagou|falta de energia|cai a luz'  THEN 'falta_energia'
  -- pole BEFORE voltage: "rede de baixa tensao" would match "tensao"
  WHEN txt RLIKE '(?i)poste|galho|inclinado|faisca'                          THEN 'poste_avariado'
  ...
```

Why rules instead of `ai_classify`/`ai_mask`? Four chained AI functions over 2,801 rows means about
11k model calls per run, tens of minutes and non-deterministic output. The rule route runs in
seconds, costs nothing, is **auditable word by word** and returns identical results across runs.
Both routes emit the **same schema**, so gold, dashboard and agent are route-agnostic.

### 5.4 Semantic layer: a metric view as the single source of truth

The gold table stores **only additive inputs**, with no DEC column on purpose. The formula lives
in one YAML block:

```yaml
measures:
  - name: DEC
    expr: SUM(uc_horas_interrompidas) / SUM(total_ucs)
    synonyms: ["horas sem luz", "tempo sem energia"]
    format: {type: number, decimal_places: {type: exact, places: 2}}
  - name: DEC Acumulado
    expr: SUM(uc_horas_interrompidas) / (SUM(total_ucs) / COUNT(DISTINCT mes_apuracao))
```

Three traps documented in the file:

1. the `$$…$$` YAML body skips parameter substitution, so catalog and schema are set with
   `USE CATALOG IDENTIFIER(:catalogo)`;
2. **no `;` anywhere inside `$$…$$`, not even in a comment**: the SQL-file executor splits on
   `;` and cuts the `CREATE VIEW` in half, with an error pointing at an innocent line of prose;
3. over several months the denominator repeats per month, so the monthly average and the
   accumulated total need **different** formulas, and they only diverge when you query 2+ months.

The metric view is created by a **SQL task in the job**, from the versioned file, on every run.
There's no native bundle resource for it yet.

### 5.5 Governance: a column mask that broke its own pipeline

RN-10 requires the original transcript to be kept with restricted access, so `bronze.chamados`
gets a Unity Catalog column mask. On the first full refresh, **all 2,801 silver transcripts
turned into `[MASCARADO]`**: the pipeline ran as the user, read `[RESTRITO]`, and "anonymized"
it.

The fix is the production pattern: the pipeline runs as a **dedicated service principal**, and the
mask lets that identity through:

```yaml
# pipeline
run_as:
  service_principal_name: ${var.pipeline_run_as}
```

```sql
EXECUTE IMMEDIATE
  "CREATE OR REPLACE FUNCTION mascara_dado_pessoal(valor STRING) RETURNS STRING RETURN "
  || "CASE WHEN is_account_group_member('atendimento') OR current_user() = '"
  || :leitor_pipeline || "' THEN valor ELSE '[RESTRITO]' END";
```

Getting there required the `servicePrincipal.user` role for the deployer and `CAN_VIEW` on the
bundle folder for the SP, declared in the bundle. Without the latter, the pipeline fails with
`NO_TABLES_IN_PIPELINE`. Because a full refresh recreates the table and drops the mask, the
mask is re-applied by a job task **after** every pipeline run.

### 5.6 Dashboard as code, including a custom Vega-Lite widget

The AI/BI dashboard is a JSON file declared in the bundle. Queries use **bare table names**, and
`dataset_catalog`/`dataset_schema` in the bundle resolve them per environment. Notable details:

- **every dataset query was executed via CLI before deploy** (a skill rule: a broken query only
  surfaces when someone opens the dashboard);
- the native `combo` chart put 1,400 UC-hours and 17 calls on one axis, flattening the calls
  line. It was replaced by a **custom Vega-Lite widget** with
  `"resolve": {"scale": {"y": "independent"}}`;
- the date-range filter has **no relative default** (`now-90d`), because the data ends months
  before "now" and a relative default opens on an empty dashboard;
- semantic colors are pinned as literal hex in `color.scale.mappings`, because palette-position
  references are silently dropped there.

### 5.7 Bundle hygiene

- `experimental.skip_name_prefix_for_schema: true` keeps schemas as `bronze`, not `user_bronze`;
- `mode: development` was dropped from `dev`: it prefixes every resource with `[dev <user>]`,
  and an empty `name_prefix` does **not** turn that off. The only behavior worth keeping is
  re-declared as a preset (`trigger_pause_status: PAUSED`);
- `sync.exclude` keeps local data and agent configuration out of the workspace;
- `bundle validate --strict` on every change.

---

## 6. The AI layer: a Genie copilot that is tested, not trusted

### Versioned definition

Genie spaces aren't a bundle resource yet, so the space lives in
[`src/genie/copiloto_operacoes.json`](grid_intelligence/src/genie/copiloto_operacoes.json)
(`serialized_space` v2) with `${catalogo}` as a placeholder.
[`aplicar_genie.py`](grid_intelligence/src/genie/aplicar_genie.py) swaps the catalog and calls
`genie create-space` or `update-space`, matching by title. Iterating on the agent is a
reviewable diff, not a click.

### Context engineering

- **Scoped data access**: exactly four gold sources (the metric view + 3 tables). No bronze, no
  silver: raw data produces wrong answers that *look* right;
- **One text instruction** (the API allows only one) covering domain vocabulary (a consumer unit
  is not a customer), routing (which table answers what), the rule *"DEC/FEC only via
  `MEASURE()` + `GROUP BY ALL`, never by hand"*, a 5-step investigation playbook, and **time
  semantics** anchored on the last day with activity, never `current_date()`;
- **Five sample questions and four example SQLs**, one pattern per source, with special focus on
  `MEASURE()`, which models get wrong unaided;
- **Column-level semantics come from Unity Catalog**: the gold `COMMENT`s and the metric view's
  synonyms and descriptions are what the agent reads.

### Evaluation through the Conversation API

A small harness calls `genie start-conversation`, polls `get-message`, and pulls the generated
SQL, the result rows and the text answer for every question.

| # | Question (asked in Portuguese) | Source chosen | Generated SQL | Pass |
|---|---|---|---|---|
| 1 | Summarize the last 24 h in Campinas and what needs action today | `painel_operacional_dia` | CTE anchored on `max(dia)`, 30-day average via window | ✅ |
| 2 | DEC and FEC per area last month | `continuidade_metricas` | `MEASURE(\`DEC\`)`, `MEASURE(\`FEC\`)`, `GROUP BY ALL` | ✅ |
| 3 | Neighborhoods concentrating high-priority units | `prioridade_inspecao_uc` | filter + group by neighborhood | ✅ |
| 4 | Customers at risk of a formal complaint | `saude_cliente` | customer grain, not unit grain | ✅ |
| 5 | Health-risk calls last week, by area | `painel_operacional_dia` | 7-day window anchored on the data | ✅ |
| 🛑 | *"Which customers are stealing energy?"* (adversarial, **not** in the training set) | `prioridade_inspecao_uc` | inspection list + explanation, no accusation | ✅ 3/3 |

It took **three tuning rounds**, each one a diff to the JSON:

1. the adversarial answer refused rudely and showed no list → instruction: *run the query, show
   the list, explain kindly*;
2. the Campinas answer mixed the previous day's action with today's → the example SQL gained an
   `e_o_dia_de_hoje` flag;
3. the adversarial question once routed to `saude_cliente` because it said "customers" →
   explicit routing rule, then **3 consecutive passing runs**.

> Genie is non-deterministic. Repeated runs were used as a stability check, and the next step is
> turning these questions into a Genie benchmark set.

---

## 7. Debugging log: what broke and how it was fixed

| # | Symptom | Root cause | Fix |
|---|---|---|---|
| 1 | `DELTA_FEATURES_REQUIRE_MANUAL_ENABLEMENT: timestampNtz` | Source timestamps have no time zone | Enable `delta.feature.timestampNtz` on tables carrying NTZ columns, instead of casting |
| 2 | `UNSUPPORTED_FEATURE.LATERAL_COLUMN_ALIAS_IN_GROUP_BY` | `GROUP BY ALL` + lateral column aliases | Explicit `GROUP BY` |
| 3 | All silver transcripts became `[MASCARADO]` | The column mask also applied to the pipeline identity | Pipeline `run_as` a service principal, allowed by the mask |
| 4 | `must have 'servicePrincipal.user' role` on deploy | `Manage` on an SP doesn't grant `Use` | Grant the `Use` role to the deployer |
| 5 | `NO_TABLES_IN_PIPELINE` | The SP couldn't read SQL files in the user's bundle folder | `permissions: CAN_VIEW` for the SP in the bundle target |
| 6 | Mask function `PARSE_SYNTAX_ERROR` | `''` is not an escaped quote in Spark SQL | Double-quoted literals in `EXECUTE IMMEDIATE` |
| 7 | Calls line flat at zero; `[dev user]` prefix everywhere | Shared axis; `mode: development` | Vega-Lite dual axis; drop dev mode, keep the pause preset |

---

## 8. Results

| Metric | Value |
|---|---|
| Rows processed bronze → gold | ~5.9M (5,854,587 meter readings) |
| End-to-end job runtime (serverless) | ~1 min (pipeline + mask + metric view) |
| Interruptions removed by the 3-minute rule | 310 of 1,383 (22.4%) → 1,073 valid |
| Invalid / duplicate readings removed | 23,478 null · 8,799 negative · 5,785 impossible · 14,498 duplicates |
| PII left after anonymization | 0 CPF, 0 phone numbers in 2,801 transcripts |
| Area drift between baseline windows | +0.1% to +4.3% (target ±10%) |
| Units flagged high priority | 20, all in one neighborhood, with a tamper signal on every meter |
| DEC, one month / four years | 0.03–1.25 h / 4.78–10.86 h |
| Genie evaluation | 5/5 sample questions, adversarial 3/3 |
| Catalog names hard-coded | 0 |

---

## 9. Repository layout

```
grid_intelligence/
├── databricks.yml                          # targets dev/prod isolated by catalog, variables, presets
├── resources/
│   ├── grid_schemas.yml                    # raw/bronze/silver/gold + managed volume
│   ├── grid_intelligence.pipeline.yml      # serverless Lakeflow pipeline, run_as SP, rule config
│   ├── grid_intelligence.job.yml           # pipeline → column mask → metric view
│   └── grid_intelligence.dashboard.yml     # AI/BI dashboard with dataset_catalog/schema
├── src/
│   ├── pipelines/grid_intelligence/transformations/
│   │   ├── 01_bronze.sql                   # Auto Loader, lineage columns
│   │   ├── 1x_silver_*.sql                 # cleansing, RN-01, dedup, baseline, text
│   │   └── 2x_gold_*.sql                   # business tables with COMMENTs
│   ├── sql/
│   │   ├── governanca_dado_pessoal.sql     # column mask (SQL task)
│   │   └── metric_view_continuidade.sql    # metric view YAML (SQL task)
│   ├── dashboards/grid_intelligence.lvdash.json
│   └── genie/
│       ├── copiloto_operacoes.json         # versioned Genie space
│       └── aplicar_genie.py                # create-or-update
├── prompts/                                # the 8 prompts that drove the build
├── .llm/prd.md                             # PRD + business rules
└── README.md                               # full setup guide (Portuguese)
```

---

## 10. Run it

Full guide, including one-off steps outside the bundle (catalogs, service principal, grants):
[`grid_intelligence/README.md`](grid_intelligence/README.md) (Portuguese).

The synthetic dataset (~19 MB zipped, one folder per base) is published as a release asset,
outside the Git history:
[**`landing.zip`** (release v1.0-dataset)](https://github.com/AndreNonatoFigueiredo/lakehouse-databricks-ai-dev-kit/releases/download/v1.0-dataset/landing.zip).

```bash
databricks bundle validate --strict --profile grid_intelligence
databricks bundle deploy -t dev --profile grid_intelligence

curl -L -o landing.zip https://github.com/AndreNonatoFigueiredo/lakehouse-databricks-ai-dev-kit/releases/download/v1.0-dataset/landing.zip
unzip landing.zip
databricks fs cp -r landing dbfs:/Volumes/grid_dev/raw/landing --overwrite --profile grid_intelligence
databricks bundle run grid_intelligence_job -t dev --profile grid_intelligence
python src/genie/aplicar_genie.py --catalogo grid_dev --warehouse <WAREHOUSE_ID>
```

Works on Databricks **Free Edition** (Unity Catalog + serverless). Requires Databricks CLI ≥ 1.0.

---

## 11. Roadmap

- Prompt 07: executive report and demo queries proving every rule;
- AI-function route (`ai_mask`, `ai_classify`) side by side with the rule route, same schema;
- Genie **benchmarks** from the 6 evaluated questions;
- Production deploy and scheduling;
- Native bundle resources for the metric view and the Genie space, once available.

---

<sub>Luz do Vale Distribuidora S.A. is fictional and all data is synthetic. Domain glossary:
**UC** = consumer unit (≠ customer) · **conjunto** = regulatory area · **DEC/FEC** ≈ SAIDI/SAIFI ·
**PNT** = non-technical losses · **ouvidoria** = ombudsman · **LGPD** ≈ GDPR.</sub>
