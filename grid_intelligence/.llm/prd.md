# PRD — Grid Intelligence

Plataforma de dados e IA da **Luz do Vale Distribuidora S.A.** (distribuidora fictícia de energia
elétrica) no Databricks. Este é o documento de referência de todos os prompts do projeto.

## 1. Domínio e problema

A distribuidora opera sob regulação da ANEEL e tem três dores simultâneas, todas mensuráveis em
dinheiro:

1. **Continuidade do fornecimento.** Interromper além do limite regulatório gera compensação
   financeira automática ao consumidor. Em 2024 as distribuidoras brasileiras pagaram mais de
   R$ 1,1 bilhão em compensações.
2. **Perdas não técnicas.** Energia distribuída e não faturada: furto, fraude e erro de medição.
   Em 2025 somaram ~R$ 11,5 bilhões, dos quais ~R$ 7,9 bilhões foram repassados à tarifa.
3. **Atendimento ao cliente.** Milhares de ligações viram transcrição e ninguém lê. Dentro delas
   está o aviso antecipado da reclamação na ouvidoria.

## 2. Glossário

Use estes termos, sem sinônimo aproximado.

| Termo | Definição |
|---|---|
| **UC (Unidade Consumidora)** | O ponto de entrega de energia. **Não é sinônimo de cliente**: um cliente pode ter várias UCs |
| **Conjunto** | Subdivisão geográfica da área de concessão. É a unidade de agregação do regulador |
| **DEC** | Duração Equivalente de Interrupção por UC: tempo médio, em horas, sem fornecimento |
| **FEC** | Frequência Equivalente de Interrupção por UC: número médio de interrupções |
| **PNT** | Perdas Não Técnicas |
| **Prioridade de inspeção** | Classificação de quanto uma UC merece visita técnica |

## 3. Regras de negócio

| Regra | Enunciado |
|---|---|
| **RN-01** | Só interrupções com **3 minutos ou mais** entram na apuração de DEC e FEC. A regra vive na camada de transformação, nunca no relatório |
| **RN-02** | *(numeração reservada; não definida nesta versão)* |
| **RN-03** | *(numeração reservada; não definida nesta versão)* |
| **RN-04** | DEC e FEC têm **uma única definição** no sistema, consumida por dashboard, agente e relatório |
| **RN-05** | *(numeração reservada; não definida nesta versão)* |
| **RN-06** | Uma UC é candidata a inspeção quando o consumo cai em **dois eixos simultâneos**: contra o próprio baseline **e** enquanto a vizinhança permanece estável. Só o primeiro eixo apontaria o bairro inteiro depois de um apagão |
| **RN-07** | A saída da detecção é **prioridade de inspeção** (alta, média, baixa). **Nunca** um rótulo de fraude, furto ou culpa. Queda de consumo também é mudança de morador, imóvel desocupado, defeito de medidor e erro de leitura. Nenhuma coluna, variável ou comentário pode usar "fraude", "furto" ou "culpado" como rótulo de saída |
| **RN-08** | *(numeração reservada; não definida nesta versão)* |
| **RN-09** | Dado pessoal em transcrição é **mascarado antes** de qualquer análise de conteúdo |
| **RN-10** | O texto original identificado é preservado com **acesso restrito**. Duas proteções coexistem: uma na leitura, outra na análise |
| **RN-11** | A ingestão **não filtra, não corrige e não aplica regra de negócio**. Leitura inválida de medidor é um fato sobre o medidor; filtrar na ingestão é destruição de evidência |
| **RN-12** | Todo registro ingerido carrega **origem e momento de ingestão** |
| **RN-13** | O agente conversacional acessa **apenas a camada de negócio** (gold) |
| **RN-14** | As entidades da **gold** carregam descrição em linguagem de negócio, porque é o que o agente lê. Bronze e silver não precisam: são passagem |

## 4. Modelo de informação

### Bases de origem (Parquet, sintéticas)

| Base | Grão | Volume |
|---|---|---|
| `unidades_consumidoras` | uma por ponto de entrega (UC) | 4.000 |
| `interrupcoes` | uma por evento de rede | 1.383 |
| `consumo_diario` | uma por UC por dia | ~5,85 milhões (4 anos) |
| `chamados` | uma por ligação, com transcrição | 2.801 |

Características: quatro anos de histórico, carga crescendo **30% ao ano**, **sazonalidade de
verão** no atendimento (dezembro a março recebem quase o dobro de ligações).

**Defeitos propositais:** consumo nulo, negativo ou fisicamente impossível, linhas duplicadas e
interrupções abaixo de 3 minutos. Não são bug: existem para que as validações de qualidade e a
RN-01 tenham o que fazer.

### Relações

- UC pertence a um **conjunto**. Conjunto é o grão de DEC/FEC.
- `consumo_diario` e `chamados` referenciam a UC.
- `interrupcoes` afeta UCs de um conjunto. DEC/FEC = soma das interrupções válidas (RN-01)
  sobre o total de UCs do conjunto.

### Camadas

| Schema | Papel |
|---|---|
| `raw` | Volume `landing`: uma pasta por base, com os arquivos Parquet. A pasta é o contrato com a bronze |
| `bronze` | Cópia fiel da origem, com origem e momento de ingestão (RN-11, RN-12) |
| `silver` | Cadastro limpo, regra dos 3 minutos, deduplicação, baseline de consumo, transcrições mascaradas |
| `gold` | Entidades de negócio comentadas e a metric view de DEC/FEC. Única camada que o agente lê |

### Ambientes

O isolamento é **por catálogo**. Os schemas têm o mesmo nome nos dois lados, então o mesmo SQL
roda em qualquer ambiente.

| Target | Catálogo |
|---|---|
| `dev` | `grid_dev` |
| `prod` | `grid_intelligence` |

## 5. Entregas de negócio

1. **Continuidade:** DEC e FEC por conjunto e período, com uma única definição (metric view),
   para antecipar o estouro do limite regulatório e a compensação.
2. **Prioridade de inspeção (PNT):** UCs ranqueadas em alta, média ou baixa pela regra de dois
   eixos (RN-06), nunca com rótulo de culpa (RN-07).
3. **Voz do cliente:** transcrições mascaradas (RN-09) e enriquecidas (tema, sentimento, risco de
   ouvidoria).
4. **Copiloto e relatório:** dashboard AI/BI, agente conversacional em português sobre a gold
   (RN-13) e relatório executivo.

## 6. Convenções

- Texto e nomes em português do Brasil; entidades, colunas e arquivos **sem acentuação**.
- Catálogo vem de `${var.catalog}`; schema vem de `${resources.schemas.<camada>.name}`. Nada
  disso escrito literalmente no código.
- Nenhum modelo de IA fixado no código: usar as funções `ai_*` do Databricks.
- Perfil da CLI: `grid_intelligence`.
- **Simplicidade:** sem expectations, `CONSTRAINT`, `TBLPROPERTIES` ou `CLUSTER BY`; `COMMENT`
  só na gold e na metric view; regra de negócio vira `WHERE`; `SELECT` direto em vez de CTEs
  encadeadas; comentário só onde a decisão não é óbvia. Validação extra é proposta em uma linha,
  não implementada.

## 7. Roadmap

| # | Prompt | Entrega |
|---|---|---|
| 00 | Setup | PRD, catálogos, schemas e volume |
| 01 | Camada bronze | Ingestão fiel do volume, sem regra de negócio |
| 02 | Silver: os números | Cadastro limpo, regra dos 3 minutos, dedup e baseline |
| 03 | Silver: o texto | Anonimização e enriquecimento das transcrições |
| 04 | Camada gold | As quatro entregas de negócio e a metric view de DEC/FEC |
| 05 | Dashboard | Painel AI/BI sobre a gold |
| 06 | Agente | Copiloto conversacional em português |
| 07 | Relatório e demonstração | Relatório executivo e as queries que provam tudo |
