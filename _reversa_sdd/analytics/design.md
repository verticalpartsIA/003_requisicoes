# analytics, Design Técnico

> Spec `design.md` da unit **Analytics**: o COMO.
> Fontes lidas: `src/features/analytics/api.ts` (`:1-775`) e `approvals-by-level.ts` (`:1-104`), por inteiro; `src/routes/analytics.tsx` por trechos (`:60-250`, `:320-860`, blocos de KPI, `:898-1200` por títulos, `:1200-1295`, `:1660-1700`, exportação `:579-684` e diálogo `:1784-1898` por amostragem); `src/components/app-sidebar.tsx:99-102`; lista de casos de `__tests__/approvals-by-level.test.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/analytics` | `src/routes/analytics.tsx` | Qualquer usuário logado (sem `AccessGuard`); o menu só mostra a `admin`, `comprador`, `aprovador` | Título "Analytics — VPRequisições"; sem `validateSearch`; estado inteiro em `useState` 🟢 (`:77-88`, `app-sidebar.tsx:101`) |

### Server functions 🟢 (`createServerFn`, `POST`, chave de serviço, ambas começam por `verifyAccessToken`)

| Função | Entrada (zod) | Saída |
|--------|---------------|-------|
| `getAnalytics` | `accessToken`, `period` (`30d`, `3m`, `6m`, `12m`), `module` (texto, padrão `"Todos"`), `compare` (`none`, `previous_period`, `same_period_last_year`, padrão `none`) | `AnalyticsPayload` |
| `getApprovalsByLevel` | `accessToken`, `from` e `to` (`aaaa-mm-dd`), `module` (padrão `"Todos"`), com a regra `from <= to` ("A data inicial deve ser anterior à final.") | `ApprovalsByLevelResult` |

### Tipos principais 🟢

| Tipo | Conteúdo |
|------|----------|
| `AnalyticsPayload` (`api.ts:82-151`) | `kpis` (total, ciclo, SLA, aprovação, cada um com variação), `volumeTrend`, `moduleDist`, `stageDuration`, `slaByModule`, `slaBreakdown`, `slaTrend`, `approvalsByLevel`, `quality`, `efficiency`, `topBuyers`, `financial` (totais, economia, série mensal, gasto por módulo, fornecedores), `bottlenecks`, `feed`, `live`, `generatedAt` |
| `ApprovalDecisionRow`, `LevelSummary`, `ApprovalsByLevelResult` (`approvals-by-level.ts:2-21`) | linha de `approvals`; resumo por nível (aprovadas e reprovadas, contagem e valor); `levels` e `totals` |
| Tipos internos (`api.ts:33-80`) | `Requisition`, `Approval`, `Quotation`, `QuotationSupplier`, `Purchase`, `AuditLog`, `Profile` |

### Constantes e funções puras

| Símbolo | Efeito |
|---------|--------|
| `STAGE_TARGETS` (exportado) | `GESTOR` 24, `COTAÇÃO` 72, `APROVAÇÃO` 72, `COMPRA` 48, `RECEBIMENTO` 168 (horas) 🟢 |
| `MODULE_META` | `M1` a `M6` com nome e cor (`Produtos`, `Viagens`, `Serviços`, `Manutenção`, `Frete`, `Locação`); **M7 não aparece** 🟢 |
| `periodStart(period, now)` | Subtrai 30 dias ou 3, 6, 12 meses (qualquer outro valor cai em 12 meses) 🟢 |
| `stageInstances(req, logs)` | Instâncias de etapa concluídas, pela trilha 🟢 |
| `currentStageInfo(req, logs)` | Início, meta e etapa da requisição aberta; `null` se não aberta 🟢 |
| `percentile(sorted, p)` | Posição `ceil(p/100 × n) − 1`, sem interpolação; 0 se vazio 🟢 |
| `hoursBetween`, `round1`, `monthLabel` ("Jan/26"), `dayLabel` ("05/03") | Auxiliares 🟢 |
| `brtRange(from, to)` | `[from 00:00:00.000-03:00, to 23:59:59.999-03:00]` em ISO UTC 🟢 |
| `aggregateApprovalsByLevel(rows, opts)` | Agrega por nível (ver fluxo C) 🟢 |

### Modelo de dados lido 🟢 (nenhuma escrita na unit)

| Tabela | Colunas | Teto |
|--------|---------|------|
| `requisitions` | `id`, `ticket_number`, `module`, `status`, `urgency`, `requester_name`, `created_at`, `completed_at`; filtro de módulo; `order=created_at.asc` | 10 000 |
| `approvals` | `requisition_id`, `approval_level`, `total_value`, `decision`, `decided_at`, `created_at` | 10 000, sem `order` |
| `quotations` | `id`, `requisition_id`, `started_at`, `completed_at` | 10 000, sem `order` |
| `quotation_suppliers` | `quotation_id`, `supplier_name`, `price`, `is_winner` | 10 000, sem `order` |
| `purchases` | `requisition_id`, `supplier_name`, `supplier_price`, `buyer_id`, `created_at` | 10 000, sem `order` |
| `audit_logs` | `requisition_id`, `ticket_number`, `action`, `actor_name`, `created_at`, `new_status`; `order=created_at.desc` | **5 000** |
| `profiles` | `id`, `full_name`, `email` | 1 000 |

## Fluxo Principal

### A. Carregar o painel (`AnalyticsPage`)

1. Estado inicial: `period = 3m`, `moduleFilter = Todos`, `compareMode = none`, `activeTab = executive`. (`analytics.tsx:504-511`)
2. Com sessão, `fetchData()` chama `getAnalytics` com `getAccessToken()`; a primeira carga mostra um indicador, e mudar período, módulo ou comparação refaz a chamada (`useCallback` com essas dependências). Erro: `console.error`; sem dado, "Não foi possível carregar as métricas." e "Tentar novamente". (`:524-550`, `:686-704`)
3. Um `setInterval` de 60 s chama a versão **silenciosa** (`fetchRef`), sem indicador e sem aviso de falha; `lastRefresh` mostra a hora ("Atualizado HH:mm"). (`:552-559`, `:1670-1690`)
4. Renderiza: cabeçalho com três seletores (módulo, período, comparação) e "Exportar"; faixa de comparação (com "Remover"); quatro abas; fileira de KPIs (comum); conteúdo da aba; bloco "Hoje" e o feed, em outro contêiner, **fora** das abas. (`:713-898`, `:1665-1780`)

### B. `getAnalytics`, passo a passo 🟢 (`api.ts:270-740`)

```mermaid
flowchart TD
  A[verifyAccessToken] --> B[janela: start..now; comparação: cmpStart..cmpEnd]
  B --> C[7 consultas em paralelo com tetos]
  C --> D[recorte em memória: reqs na janela, cmpReqs, mapas por id e por requisição]
  D --> E[instâncias de etapa de TODAS as requisições; filtra por término na janela e módulo]
  E --> F[KPIs: total, ciclo, SLA, aprovação, variações]
  E --> G[duração por etapa, SLA por módulo, tendência de 6 meses]
  D --> H[abertas: no prazo, em risco, excedidas, gargalos]
  D --> I[aprovações por alçada, qualidade, eficiência]
  D --> J[compradores, financeiro, economia, gasto, fornecedores]
  D --> K[feed de 20 eventos e métricas de hoje]
  F & G & H & I & J & K --> L[AnalyticsPayload com generatedAt]
```

1. **Janela:** `periodStart`; `windowMs = now − start`; `previous_period` = `[start − windowMs, start]`; `same_period_last_year` = `[start, now]` recuados um ano. (`:275-289`)
2. **Leitura:** as sete consultas de uma vez, **sem** filtro de data (exceto o de módulo em `requisitions`). (`:300-328`)
3. **Mapas:** `reqById`; `logsByReq` (os eventos chegam em ordem decrescente e cada lista é **invertida** para crescente, de modo que `find` pega o **primeiro** evento da ação). (`:347-356`)
4. **Instâncias:** para **todas** as requisições (não só as da janela), `stageInstances`; depois filtra as que terminaram na janela e pertencem ao módulo. (`:361-375`)
5. **KPIs** (RN-09 a RN-13): total (criadas na janela), ciclo (`completed_at − created_at`, arredondado em horas), SLA (parcela dentro da meta, uma casa), taxa de aprovação (decisões `approved` ÷ `approved + rejected`), com `pctDelta` (percentual, nulo se base zero) ou diferença simples. (`:383-420`)
6. **Volume:** `buckets` por dia (30) ou por mês (3, 6, 12) com `Date` local do servidor; cada linha traz `month` (rótulo) e uma contagem por `M1`–`M6`. (`:422-451`)
7. **Distribuição e etapas:** `moduleDist` (módulos permitidos); `stageDuration` (média, mediana, P95, meta, amostras). (`:453-484`)
8. **SLA por módulo e abertas:** para cada módulo `compliance`; para cada requisição em `OPEN` e do módulo, `currentStageInfo` → horas até agora → excedida (> meta), em risco (> 75 %) ou no prazo; as excedidas viram `bottlenecks` ordenados por `horas/meta`, **cortados em 8**. (`:486-516`, `:735`)
9. **Tendência de SLA:** 6 meses fixos, a partir de `instancesAll` (respeita o módulo, não a janela). (`:518-527`)
10. **Alçada, qualidade, eficiência:** conforme RN-26, RN-30, RN-31. (`:529-575`)
11. **Compradores e financeiro:** agregações por **nome** de comprador e de fornecedor; economia por cotação (`maxPrice − preço do vencedor`, só com vencedor e duas propostas ou mais); série mensal por rótulo de mês, vazia no `30d`; gasto por módulo com percentual. (`:577-661`)
12. **Feed e "hoje":** 20 eventos mais recentes (sem `VPCLICK_TASK_CREATED`, filtrados por módulo); `live` com requisições de hoje, valor aprovado hoje (sem filtro de módulo), gargalos ativos e SLA. (`:663-697`)
13. **Resposta:** objeto único com todos os blocos; `savingsPct = economia ÷ (vencedores + economia)`. (`:701-739`)

### C. `getApprovalsByLevel` e `aggregateApprovalsByLevel` 🟢

1. Valida o token; `brtRange(from, to)` gera `startIso` e `endIso`. (`api.ts:755-756`)
2. Em paralelo: `approvals` com `decision in (approved, rejected)` e `decided_at` entre os dois extremos (limite 10 000), e todas as `requisitions` (`id`, `module`, limite 10 000). (`api.ts:758-766`)
3. Monta o mapa `id → módulo` e chama `aggregateApprovalsByLevel`: ignora decisões fora de `approved` e `rejected`, sem data, de data inválida, fora da janela ou de outro módulo; fica com a **decisão mais recente** por requisição; soma por nível (1 a 3; outro nível é ignorado); valor nulo = 0; arredonda a duas casas; totais somando os níveis. (`approvals-by-level.ts:42-104`)
4. Na tela, `ApprovalsByLevelCard` guarda `range`, `result`, `loading`, `error` e um contador `requestId` para **descartar respostas atrasadas**; refaz a chamada quando mudam `from`, `to` ou `module`; não chama com período inválido. (`analytics.tsx:347-374`)

### D. Exportação 🟢 (`analytics.tsx:579-684`)

1. `buildRows` escolhe cabeçalho e linhas a partir de `data`: executivo (`volumeTrend` por módulo), SLA (`stageDuration`), financeiro (`spendByModule`), operacional (`topBuyers`).
2. **PDF:** `jsPDF` carregado sob demanda, título e linha de período e módulo, colunas de largura igual (`180 / colunas`), nova página aos 280 mm.
3. **CSV** e **"Excel"**: texto com BOM; o CSV usa vírgula e aspas duplicadas; o "Excel" usa tabulação e extensão `.xls`; baixa por `Blob` e `<a download>`, revogando a URL em 30 s.
4. Exibe o nome do arquivo gerado; nenhuma falha é tratada (`try/finally` só desliga o indicador).

```mermaid
sequenceDiagram
  participant T as Tela (/analytics)
  participant S as getAnalytics
  participant D as Postgres (service role)
  T->>S: { accessToken, period, module, compare }
  S->>S: verifyAccessToken
  S->>D: 7 consultas em paralelo (tetos 10000/5000/1000)
  D-->>S: linhas
  S->>S: cálculo em memória (KPIs, etapas, SLA, finanças, feed)
  S-->>T: AnalyticsPayload
  T->>T: a cada 60 s, repete sem indicador
  T-)T: drill-down: navigate /movimentacoes?module=... ou ?ticket=...
```

## Fluxos Alternativos

- **Sem dados no período:** SLA, ciclo e taxa viram nulos ("—"); o medidor mostra "Sem dados no período"; o gráfico de aprovações mostra "Nenhuma decisão de aprovação no período"; economia mostra "Nenhuma cotação com múltiplas propostas no período". 🟢
- **Base de comparação zero:** variação nula, e a tela mostra "no período selecionado". 🟢 (`DeltaLine`, `:186-188`)
- **Falha da primeira carga:** painel de erro com "Tentar novamente". 🟢
- **Falha de uma recarga de 60 s:** nada acontece, os dados antigos ficam. 🟢
- **Token inválido:** `getAnalytics` lança "Sessão inválida ou expirada. Faça login novamente." 🟢
- **Período inválido no cartão:** mensagem em vermelho e nenhuma chamada. 🟢
- **Erro no cartão:** "Não foi possível carregar as aprovações." e `console.error`. 🟢
- **Resposta antiga chega depois da nova:** descartada pelo `requestId`. 🟢
- **Módulo desconhecido na chamada direta:** o texto entra na consulta (RN-03); o resultado depende do que o PostgREST fizer com o parâmetro. 🟡
- **Requisição sem eventos de etapa:** não gera instância concluída; se estiver aberta, o início cai na criação. 🟢
- **Item de feed desconhecido:** rótulo é o código com `_` trocado por espaço e ícone padrão. 🟢

## Dependências

- **Supabase** pela chave de serviço (`supabaseRest`): `requisitions`, `approvals`, `quotations`, `quotation_suppliers`, `purchases`, `audit_logs`, `profiles`. 🟢
- **`lib/server-auth::verifyAccessToken`** e **`lib/auth-token-client::getAccessToken`**; `useAuth` (`session`). 🟢
- **`recharts`** (área, barras, linhas, pizza, radial) e `ChartContainer`, `ChartTooltip` do UI próprio; **`jspdf`** (importação dinâmica). 🟢
- **`@tanstack/react-router`** (`createFileRoute`, `Link`, `useNavigate`) para o drill-down a `/movimentacoes` (parâmetros `ticket` e `module`). 🟢
- **UI:** `Card`, `Tabs`, `Select`, `Button`, `Dialog`, `Input`, `Label`, `Badge`; `lucide-react`. 🟢
- **Trilha de auditoria** (`audit_logs`): depende de as outras units gravarem `GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `APPROVAL_REJECTED`, `PURCHASE_CONFIRMED`, `RECEIPT_REGISTERED`, `REQUISITION_EDITED`. 🟡 (nomes lidos aqui; gravação nas units dos estágios)
- **SQL de SLA** (migração `035`): fonte duplicada das metas. 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Um só pacote calculado no servidor, em memória, a cada chamada | `api.ts:261-740` | 🟢 |
| Chave de serviço depois da verificação do token, porque a leitura direta pelo navegador não alcançaria os dados de todos | comentário em `api.ts:271-273` | 🟢 |
| Ler as tabelas **sem filtro de data** e recortar em memória, para não perder histórico de tickets antigos | comentário em `api.ts:293-299` | 🟢 |
| Tempo de etapa pela trilha de auditoria, não por colunas de data | `stageInstances`, `api.ts:189-226` | 🟢 |
| Metas de SLA em constante exportada, repetindo o SQL | comentário em `api.ts:12-15` | 🟢 |
| Janela de "em risco" a 75 % da meta | `api.ts:513` | 🟢 |
| Dois cálculos de "aprovações por alçada": um no pacote, outro puro e testável em arquivo próprio, com Brasília fixo | `api.ts:530-537`, `approvals-by-level.ts` | 🟢 |
| Cálculo puro separado da E/S (`aggregateApprovalsByLevel`, `brtRange`) para permitir teste | `approvals-by-level.ts` | 🟢 |
| Atualização por sondagem de 60 s em vez de assinatura em tempo real | `analytics.tsx:552-559` | 🟢 |
| Drill-down de cada número até os tickets em `/movimentacoes` | comentário em `analytics.tsx:568-570` | 🟢 |
| Quatro abas com conteúdo próprio, só os KPIs em comum | comentário em `analytics.tsx:~893-897` | 🟢 |
| Exportação a partir dos dados já na tela, sem nova chamada | `analytics.tsx:579-684` | 🟢 |
| Descartar respostas fora de ordem no cartão por nível | `requestId`, `analytics.tsx:352-371` | 🟢 |

## Estado Interno

- **`AnalyticsPage`:** `period`, `moduleFilter`, `compareMode`, `activeTab`, `data`, `loading`, `lastRefresh`, `exportOpen`, `exportReportType`, `exportFormat`, `exportLoading`, `exportDone`; `fetchRef` guarda a última função de carga para o `setInterval`. 🟢 (`:501-559`)
- **`ApprovalsByLevelCard`:** `range` (padrão: últimos 30 dias), `result`, `loading`, `error`, `requestId` (ref). 🟢
- **Derivados:** `compareLabel`, `slaTotalOpen`, `activeModules`, `invalid`. 🟢
- **Persistência:** nenhuma no navegador; filtros e aba voltam ao padrão ao recarregar e não vão para a URL. 🟢
- **Estado no servidor:** nenhum; cada chamada recalcula tudo. 🟢

## Observabilidade

- **Erros:** `console.error("[analytics]", err)` e `console.error("[analytics] approvals-by-level", err)` no navegador; o servidor não registra nada. 🟢
- **`generatedAt`** no pacote (ISO) e "Atualizado HH:mm" na tela. 🟢
- **Sem métrica de tempo de consulta**, de truncamento por teto, nem de uso do painel. 🟢
- **Testes:** 8 casos de `brtRange` e `aggregateApprovalsByLevel` (conta e soma por nível; separa reprovadas e ignora pendentes; janela e bordas em Brasília; decisão mais recente; filtro de módulo; valor nulo e vazio; níveis fora de 1 a 3). `getAnalytics` e a tela sem teste. 🟡 (nomes dos casos lidos; corpo não relido)

## Riscos e Lacunas

- 🔴 **Dados da empresa para qualquer logado:** sem papel no servidor nem na rota (RN-01, RN-02). 🟢
- 🔴 **Filtro de módulo concatenado sem codificação nem lista fechada** (RN-03). 🟢
- 🔴 **Tetos silenciosos** (5 000 eventos, 10 000 linhas, 1 000 perfis) e consultas sem `order`: métricas subestimadas ou arbitrárias com o crescimento (RN-44, RN-45). 🟢
- 🟡 **Custo:** sete consultas completas e cálculo em memória a cada 60 s por aba aberta; `audit_logs` desc com teto de 5 000 e `find` linear por requisição; `profiles.find` dentro de laço de compras (quadrático em compras × perfis). 🟡
- 🟡 **Primeiro evento de cada ação:** devoluções e reenvios não geram instâncias novas (RN-16). 🟡
- 🟡 **`APPROVAL_GRANTED` como início de `COMPRA` e `APPROVAL_REJECTED` como fim alternativo de `APROVAÇÃO`:** uma requisição reprovada tem etapa de aprovação medida mas nenhuma de compra; reaprovações usam o primeiro `APPROVAL_GRANTED`. 🟡
- 🟡 **Fusos:** servidor local no pacote, Brasília no cartão (RN-08); o mês e o dia podem trocar de bucket perto da meia-noite. 🟡
- 🟡 **`approvalsByLevel` do pacote conta linhas, o cartão conta requisições** (RN-28). 🟢
- 🟡 **Nome como chave** de comprador e de fornecedor (RN-32, RN-35). 🟢
- 🟡 **"Valor aprovado hoje" ignora o filtro de módulo**; `live.slaCompliance` repete o KPI. 🟢
- 🟡 **Código residual:** `void reqIdsInWindow` mantém uma variável sem uso. 🟢 (`api.ts:554`, `:699`)
- 🟡 **Metas duplicadas** (código e SQL `035`) e **M7 fora** de `MODULE_META` (o Quadro de Comando não aparece em nenhum gráfico). 🟢/🟡
- 🟡 **`periodStart` cai em 12 meses para qualquer valor desconhecido**, embora o zod já limite os quatro. 🟢
- 🟡 **Exportação** sem tratamento de erro; "Excel" é texto com tabulação; PDF com colunas de largura igual que podem truncar. 🟢
- 🔴 **Testes:** nenhum para `getAnalytics`, `stageInstances`, `currentStageInfo`, finanças e tela. 🟢
- 🔴 **Cobertura:** não li por inteiro as quatro abas da tela (gráficos, formatadores, `FEED_META`), nem o corpo dos testes, nem a migração `035`; a gravação dos eventos de trilha fica nas units dos estágios.
