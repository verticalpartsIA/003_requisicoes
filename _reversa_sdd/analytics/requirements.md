# analytics

> Spec `requirements.md` da unit **Analytics** (painel `/analytics`: indicadores, SLA por etapa, aprovações por alçada, economia em cotações, gasto, compradores, gargalos, feed de eventos e exportação).
> Fontes lidas: `src/features/analytics/api.ts` (775 linhas) e `approvals-by-level.ts` (104), por inteiro; `__tests__/approvals-by-level.test.ts` (131, só a lista de casos); `src/routes/analytics.tsx` (1898 linhas) **por trechos**: cabeçalho e configurações (`:60-190`), `ApprovalsByLevelCard` e `AnalyticsPage` até o filtro (`:320-860`), cartões de KPI, e títulos e blocos das quatro abas, do "Hoje" e do feed (`:860-1760`, por amostragem); `src/components/app-sidebar.tsx:99-101`.
> Fora do escopo (outras units): a meta de SLA em SQL e o aviso por WhatsApp (`whatsapp-sla-links-rapidos`), o cálculo do nível de alçada (`cotacao`, `administracao`), a lista de tickets de destino (`movimentacoes`) e os rótulos de auditoria (`auditoria-e-logs`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

O `/analytics` é um painel só de leitura. Uma server function (`getAnalytics`) lê, com a chave de serviço, as tabelas do fluxo inteiro e devolve **um único pacote** (`AnalyticsPayload`) com indicadores, séries, tabelas e o feed. Outra (`getApprovalsByLevel`) alimenta o cartão "Aprovações por Nível", com datas livres. A tela atualiza sozinha a cada 60 s. 🟢

O tempo de cada etapa **não** vem de colunas de data das tabelas: é reconstruído a partir da trilha de `audit_logs` (`GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED` ou `APPROVAL_REJECTED`, `PURCHASE_CONFIRMED`, `RECEIPT_REGISTERED`). As metas por etapa estão no código (`STAGE_TARGETS`) e **repetem** as metas do SQL de SLA. 🟢

## Responsabilidades

- Calcular quatro KPIs (total de requisições, tempo médio de ciclo, conformidade de SLA, taxa de aprovação), com variação contra o período anterior ou o mesmo período do ano anterior. 🟢
- Mostrar volume por módulo, distribuição por módulo, duração por etapa (média, mediana, P95 e meta), SLA por módulo e tendência de SLA. 🟢
- Classificar as requisições abertas em no prazo, em risco e excedidas, e listar os maiores gargalos. 🟢
- Resumir aprovações por alçada (no pacote) e por nível com datas livres (cartão próprio). 🟢
- Calcular qualidade, eficiência de cotação, compradores, gasto por módulo, fornecedores e economia em cotações. 🟢
- Mostrar o que aconteceu "hoje" e os últimos 20 eventos. 🟢
- Levar dos números aos tickets em `/movimentacoes` e exportar quatro relatórios em PDF, CSV ou planilha. 🟢

## Regras de Negócio

### Acesso

- **RN-01** — A rota `/analytics` **não tem `AccessGuard` nem checagem de papel**. O item do menu só aparece para `admin`, `comprador` e `aprovador`, mas o endereço abre para qualquer usuário logado. 🟢 (`analytics.tsx:77-88`; busca por `AccessGuard` e `hasRole` no arquivo sem resultado; `app-sidebar.tsx:101-102`)
- **RN-02** — As duas server functions exigem **token válido** (`verifyAccessToken`) e **não verificam papel**: qualquer usuário autenticado recebe, pela chave de serviço, os dados operacionais e financeiros de toda a empresa. 🟢 (`api.ts:274`, `:755`)
- **RN-03** — O filtro de módulo de `getAnalytics` é um **texto livre** (`z.string()`) concatenado na consulta (`&module=eq.<valor>`) sem codificação; só o valor `"Todos"` o desliga. A tela só envia `Todos` e `M1` a `M6`. 🟢 (`api.ts:266`, `:291`)

### Janela, filtros e comparação

- **RN-04** — Períodos: `30d`, `3m`, `6m`, `12m` (padrão da tela: `3m`). O início é a data de agora menos 30 dias ou N meses; a janela vai até agora. 🟢 (`api.ts:179-186`, `analytics.tsx:504`)
- **RN-05** — Comparação (`none`, `previous_period`, `same_period_last_year`): o período anterior tem a **mesma duração** e termina onde o atual começa; o do ano anterior é o mesmo intervalo recuado um ano. 🟢 (`api.ts:279-289`)
- **RN-06** — O filtro de módulo vale para requisições, instâncias de etapa, decisões, compras, cotações, gargalos, feed e "hoje". 🟢 (`moduleAllowed`, `api.ts:358`)
- **RN-07** — As requisições são lidas **sem filtro de data** (até 10 000) e recortadas em memória, porque um ticket antigo pode ter sido aprovado ou comprado dentro do período. 🟢 (comentário em `api.ts:293-299`)
- **RN-08** — Fusos misturados: o pacote usa o **fuso do processo do servidor** (`setHours`, `getMonth`, `getDate`) para dias, meses e "hoje"; o cartão de aprovações por nível usa **Brasília (UTC-3 fixo)**. 🟡 (`api.ts:423-440`, `:681-682`; `approvals-by-level.ts:26-31`)

### KPIs

- **RN-09** — **Total de requisições:** as criadas na janela. A variação é percentual e fica nula se o valor anterior for zero ou ausente. 🟢 (`api.ts:343`, `:419-420`)
- **RN-10** — **Tempo médio de ciclo:** média, em horas inteiras, de `completed_at − created_at` das requisições **criadas na janela** que têm `completed_at`; a variação é a **diferença em horas**. A tela mostra "Nd Nh". 🟢 (`api.ts:384-396`, `analytics.tsx:~855`)
- **RN-11** — **Conformidade de SLA:** das instâncias de etapa **terminadas na janela**, a parcela com horas `<=` meta da etapa, em %, com uma casa; sem instâncias, nulo; a variação é em pontos percentuais. 🟢 (`api.ts:377-381`, `:414-415`, `:708`)
- **RN-12** — **Taxa de aprovação:** entre as **linhas de `approvals`** decididas na janela, `approved / (approved + rejected)`; decisões de outro tipo não entram; é por linha de decisão, **não** por requisição. 🟢 (`api.ts:398-417`)
- **RN-13** — Os KPIs usam bases diferentes: o ciclo e o total partem da **data de criação**; SLA, aprovação, compras e cotações partem da **data do evento**. 🟡 (decorre de `api.ts:343`, `:367-369`, `:401-403`)

### Etapas e SLA

- **RN-14** — Metas (h): `GESTOR` 24, `COTAÇÃO` 72, `APROVAÇÃO` 72, `COMPRA` 48, `RECEBIMENTO` 168. 🟢 (`api.ts:16-22`)
- **RN-15** — Instâncias concluídas, da trilha **do primeiro evento de cada ação** (`logs.find`, em ordem crescente): GESTOR = criação → `GESTOR_APPROVED`; COTAÇÃO = `GESTOR_APPROVED` → `APPROVAL_REQUESTED`; APROVAÇÃO = `APPROVAL_REQUESTED` → `APPROVAL_GRANTED` ou, se não houver, `APPROVAL_REJECTED`; COMPRA = `APPROVAL_GRANTED` → `PURCHASE_CONFIRMED`; RECEBIMENTO = `PURCHASE_CONFIRMED` → `RECEIPT_REGISTERED`. 🟢 (`api.ts:189-226`)
- **RN-16** — Ciclos repetidos (devolvida para informar, reprovada e reenviada, reaprovada) contam **só o primeiro** evento de cada ação; os ciclos seguintes não geram instâncias novas. 🟡 (decorre de `logs.find`)
- **RN-17** — Etapa atual de uma requisição aberta (`GESTOR`, `ABERTO`, `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`): `ABERTO` e `COTAÇÃO` contam como a etapa `COTAÇÃO`; o início vem do evento anterior, ou da criação se faltar. Outros status não são "abertos". 🟢 (`api.ts:229-259`, `:494`)
- **RN-18** — **No prazo:** horas até agora `<=` 75 % da meta; **em risco:** acima de 75 % até a meta; **excedida:** acima da meta. A lista de gargalos traz só as excedidas, ordenadas por `horas/meta` decrescente, **limitada a 8**; o contador de excedidas conta todas. 🟢 (`api.ts:499-516`, `:735`)
- **RN-19** — **Duração por etapa:** média, mediana e P95 (percentil por posição, sem interpolação) das horas das instâncias da janela, com uma casa; amostras = quantidade. Etapa sem amostra mostra zeros. 🟢 (`api.ts:173-177`, `:469-484`)
- **RN-20** — **SLA por módulo:** os seis módulos, sempre, mesmo com filtro de módulo. 🟢 (`api.ts:487-491`)
- **RN-21** — **Tendência de SLA:** sempre os **últimos 6 meses**, por mês de término da instância, **ignorando** o período e a comparação escolhidos (respeita o filtro de módulo). 🟢 (`api.ts:519-527`)
- **RN-22** — Faixas visuais do medidor: 95 % ou mais "Excelente", 85 % ou mais "Atenção", abaixo "Crítico". 🟢 (`analytics.tsx:145-146`)
- **RN-23** — A meta de 24/72/72/48/168 h existe também no SQL de SLA (migração `035`); as duas cópias precisam andar juntas. 🟢 (comentário em `api.ts:12-15`; `code-analysis.md`)

### Volume e distribuição

- **RN-24** — Volume: com `30d`, um grupo por **dia** (30 dias, até hoje); nos demais, um grupo por **mês** (3, 6 ou 12 meses, do mês atual para trás); cada grupo traz a contagem por módulo `M1` a `M6`, pela data de criação. Módulos fora de `M1` a `M6` não entram. 🟢 (`api.ts:423-451`)
- **RN-25** — A distribuição por módulo mostra só os módulos permitidos pelo filtro. 🟢 (`api.ts:454-459`)

### Aprovações por alçada

- **RN-26** — **No pacote** (`approvalsByLevel`): para os níveis 1, 2 e 3, **cada linha de decisão** da janela (aprovada **ou** reprovada) conta, com a soma de `total_value`; uma requisição decidida duas vezes conta duas. 🟢 (`api.ts:530-537`)
- **RN-27** — **No cartão** (`getApprovalsByLevel`): janela por datas `aaaa-mm-dd` (início `00:00:00.000` e fim `23:59:59.999`, em Brasília), só decisões `approved` ou `rejected`; **cada requisição vale uma vez**, pela decisão mais recente na janela; separa aprovadas e reprovadas, com contagem e valor por nível e totais; valor nulo vale zero; nível fora de 1 a 3 é ignorado; filtro de módulo por mapa `id → módulo`. A data inicial deve ser menor ou igual à final. 🟢 (`approvals-by-level.ts`, `api.ts:743-775`)
- **RN-28** — Por isso as duas visões de "aprovações por alçada" na mesma tela **podem divergir** (por linha e só aprovadas e reprovadas no pacote; por requisição, com separação, no cartão). 🟡 (`api.ts:530-537` contra `approvals-by-level.ts:54-85`)
- **RN-29** — O cartão traz atalhos de período ("Este mês", "Mês passado", "Últimos 30 dias", "Este ano"; padrão 30 dias), recusa período inválido, descarta respostas fora de ordem (`requestId`) e mostra "Não foi possível carregar as aprovações." em erro. 🟢 (`analytics.tsx:347-374`)

### Qualidade, eficiência e financeiro

- **RN-30** — **Qualidade:** taxa de aprovação (RN-12); rejeitadas e canceladas = requisições **criadas na janela** cujo **status atual** é `REJEITADO` ou `CANCELADO`; editadas = eventos `REQUISITION_EDITED` da janela (do filtro de módulo). 🟢 (`api.ts:540-551`)
- **RN-31** — **Eficiência:** compras criadas na janela; cotações concluídas na janela; horas médias de cotação = `completed_at − started_at` das concluídas que têm início, com uma casa. 🟢 (`api.ts:554-575`)
- **RN-32** — **Top compradores:** compras da janela agrupadas pelo **nome** do comprador (`buyer_id` → `full_name`, senão e-mail, senão "—"); cinco maiores por **quantidade de compras**, com valor total. Compradores com o mesmo nome se fundem; compras sem comprador somam em "—". 🟢 (`api.ts:577-594`)
- **RN-33** — **Total aprovado** = soma de `total_value` das decisões **aprovadas** da janela; **total comprado** = soma de `supplier_price` das compras da janela. 🟢 (`api.ts:597-599`)
- **RN-34** — **Economia:** para cada cotação concluída na janela com **vencedor** e **ao menos duas propostas com preço**, economia = maior preço − preço do vencedor (nunca negativa); soma por mês de conclusão ("proposta mais cara" × "valor contratado"); percentual = economia ÷ (soma dos vencedores + economia). Com `30d` não há série mensal. 🟢 (`api.ts:601-635`, `:729-730`)
- **RN-35** — **Gasto por módulo:** compras da janela por módulo da requisição, só módulos com compras, com percentual do total, em ordem decrescente de valor. **Top fornecedores:** cinco maiores por valor, agrupados pelo **nome** do fornecedor. 🟢 (`api.ts:637-661`)
- **RN-36** — Valores são arredondados para reais inteiros no servidor; nulos valem zero. 🟢 (`api.ts:535`, `:598-599`, `:638-661`)
- **RN-37** — A economia e o gasto usam o preço da **compra** e da **cotação**, não o valor da aprovação; não há comparação entre aprovado e comprado além dos dois totais lado a lado. 🟡

### Tempo real e feed

- **RN-38** — **"Hoje":** requisições criadas hoje, valor aprovado hoje (todas as decisões `approved` de hoje, **sem filtro de módulo**), gargalos ativos (= contagem de excedidas) e a conformidade do período. 🟢 (`api.ts:681-697`)
- **RN-39** — **Feed:** os 20 eventos mais recentes de `audit_logs`, sem `VPCLICK_TASK_CREATED`, com filtro de módulo pelo módulo da requisição ou pelo prefixo do ticket; a tela traduz a ação por um mapa próprio e, se faltar, mostra o código com sublinhados trocados por espaços. 🟢 (`api.ts:664-678`, `analytics.tsx:~220-320`)
- **RN-40** — A tela recarrega **em silêncio** a cada 60 s (sem indicador e sem tratar erro); a primeira carga mostra um indicador, e a falha mostra "Não foi possível carregar as métricas." com "Tentar novamente". Mudar período, módulo ou comparação recarrega. Uma falha numa recarga silenciosa mantém os dados antigos sem aviso. 🟢 (`analytics.tsx:524-559`, `:686-704`)

### Navegação e exportação

- **RN-41** — Drill-down: o total de requisições, a distribuição por módulo e o SLA por módulo levam a `/movimentacoes?module=<M#>`; cada gargalo leva a `/movimentacoes?ticket=<ticket>`. 🟢 (`analytics.tsx:571-576`, `:1006`, `:1096`, `:1399`)
- **RN-42** — **Exportar** gera, a partir dos dados **já carregados**, um de quatro relatórios (Executivo: volume por módulo; SLA: duração por etapa; Financeiro: gasto por módulo; Operacional: top compradores) em **PDF** (jsPDF, tabela de texto, quebra de página aos 280 mm), **CSV** (vírgula, com BOM e aspas) ou **"Excel"**, que na verdade é o mesmo texto separado por **tabulação** com extensão `.xls`. O nome é `vprequisicoes-<relatório>-<aaaa-mm-dd>`. Erros da exportação não são tratados. 🟢 (`analytics.tsx:579-684`)
- **RN-43** — As quatro abas (Executivo, SLA, Financeiro, Operacional) trocam o conteúdo; só a fileira de KPIs é comum. O bloco "Hoje" e o feed aparecem abaixo, **fora** das abas (um segundo contêiner, depois do fechamento do primeiro). A aba Executivo traz volume, medidor de SLA, distribuição, duração por etapa, SLA por módulo, aprovações por alçada, o cartão por nível, qualidade, eficiência e top compradores. 🟢 (`analytics.tsx:898`, `:1295`, `:1430`, `:1550`, `:1665-1690`; conferido na leitura do `design.md`)

### Limites de dados

- **RN-44** — As consultas têm **tetos fixos**: 10 000 linhas em `requisitions`, `approvals`, `quotations`, `quotation_suppliers` e `purchases`; **5 000** eventos em `audit_logs` (os mais recentes); **1 000** perfis. Passando disso, o cálculo trunca **sem aviso**. Pior: o teto de eventos é **menor** e vale para a trilha inteira, então requisições antigas podem perder os eventos de etapa e sair das instâncias de SLA, do tempo de etapa e dos gargalos (que caem na criação como início). 🟢/🟡 (`api.ts:309-327`; o efeito sobre as métricas decorre do código)
- **RN-45** — As consultas de `approvals`, `quotations`, `quotation_suppliers` e `purchases` não têm `order`: ao passar do teto, a linha que fica de fora é arbitrária. 🟡 (`api.ts:312-323`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Calcular os quatro KPIs com variação | Must | RN-09 a RN-13 |
| RF-02 | Reconstruir o tempo por etapa pela trilha e medir o SLA | Must | RN-14 a RN-21 |
| RF-03 | Classificar as abertas e listar gargalos | Must | RN-17, RN-18 |
| RF-04 | Filtrar por período, módulo e comparação | Must | RN-04 a RN-07 |
| RF-05 | Mostrar volume e distribuição por módulo | Should | RN-24, RN-25 |
| RF-06 | Resumir aprovações por alçada e por nível em datas livres | Should | RN-26 a RN-29 |
| RF-07 | Mostrar qualidade, eficiência, compradores, gasto, fornecedores e economia | Should | RN-30 a RN-37 |
| RF-08 | Mostrar "hoje" e o feed, com atualização de 60 s | Should | RN-38 a RN-40 |
| RF-09 | Levar aos tickets de origem | Could | RN-41 |
| RF-10 | Exportar quatro relatórios em PDF, CSV e planilha | Could | RN-42 |
| RF-11 | Exigir token (e, idealmente, papel) para os dados | Must | RN-01 a RN-03 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Dados lidos com chave de serviço só depois de validar o token | `api.ts:271-274`, `:755` | 🟢 |
| Segurança | Sem verificação de papel no servidor nem na rota; a restrição é só visual (menu) | `api.ts:274`, `analytics.tsx:77-88`, `app-sidebar.tsx:101` | 🟢 |
| Segurança | Filtro de módulo concatenado na consulta sem codificação nem lista fechada | `api.ts:266`, `:291` | 🟢 |
| Desempenho | Sete consultas em paralelo e todo o cálculo em memória a cada chamada; refeito a cada 60 s por usuário com a tela aberta | `api.ts:300-328`, `analytics.tsx:555-559` | 🟢 |
| Escalabilidade | Tetos de 10 000, 5 000 e 1 000 linhas sem paginação nem aviso | `api.ts:309-327` | 🟢 |
| Integridade | Duas metas de SLA (código e SQL) e duas definições de "aprovações por alçada" | `api.ts:16-22`, `:530-537`, `approvals-by-level.ts` | 🟢 |
| Disponibilidade | Recarga silenciosa falha sem aviso e mantém os dados antigos | `analytics.tsx:538-542` | 🟢 |
| Usabilidade | Variações contra período anterior; atalhos de data; drill-down aos tickets | `api.ts:279-289`, `analytics.tsx:376-381`, `:571-576` | 🟢 |
| Testabilidade | Só `aggregateApprovalsByLevel` e `brtRange` têm teste (8 casos); `getAnalytics`, as etapas e as finanças não | `__tests__/approvals-by-level.test.ts` | 🟢 |

> Inferido a partir do código. Validar com a diretoria, o financeiro e a TI.

## Critérios de Aceitação

```gherkin
Cenário: Painel com dados do período
  Dado um usuário autenticado
  Quando abre "/analytics" com o período de 3 meses
  Então vê os KPIs de total, ciclo, SLA e taxa de aprovação
  E o painel atualiza sozinho a cada 60 segundos

Cenário: Conformidade de SLA
  Dado 4 instâncias de etapa concluídas no período, 3 dentro da meta
  Quando o painel calcula o SLA
  Então a conformidade é 75%

Cenário: Instância sem eventos
  Dado um período sem etapas concluídas
  Quando o painel calcula o SLA
  Então o valor é nulo e a tela mostra "—" e "Sem dados no período"

Cenário: Tempo da etapa de cotação
  Dado "GESTOR_APPROVED" em T0 e "APPROVAL_REQUESTED" em T0 + 80 h
  Quando o painel mede a etapa "COTAÇÃO"
  Então a instância tem 80 horas
  E não cumpre a meta de 72 horas

Cenário: Requisição em risco
  Dado uma requisição em "APROVAÇÃO" há 60 horas (meta de 72)
  Quando o painel classifica as abertas
  Então ela conta como "em risco"

Cenário: Gargalo
  Dado uma requisição em "COMPRA" há 100 horas (meta de 48)
  Quando o painel classifica as abertas
  Então ela conta como "excedida"
  E aparece em "Gargalos Ativos" com as horas e a meta

Cenário: Comparação com o período anterior
  Dado a comparação "previous_period" e 10 requisições no período anterior
  Quando o período atual tem 15
  Então o total mostra variação de +50%

Cenário: Comparação sem base
  Dado nenhuma requisição no período anterior
  Quando o painel calcula a variação do total
  Então a variação é nula

Cenário: Filtro de módulo
  Dado o filtro "M2"
  Quando o painel carrega
  Então só entram requisições, decisões, compras e eventos do módulo "M2"

Cenário: Aprovações por nível com decisão repetida
  Dado uma requisição reprovada e depois aprovada na janela, no nível 2
  Quando o cartão "Aprovações por Nível" calcula
  Então ela conta uma vez, como aprovada

Cenário: Período inválido no cartão
  Dado a data inicial depois da final
  Quando o cartão tenta carregar
  Então vê "Informe um período válido (data inicial até a final)."
  E nada é pedido ao servidor

Cenário: Economia em cotação
  Dado uma cotação concluída com propostas de R$ 1.000 e R$ 800 e vencedor de R$ 800
  Quando o painel calcula a economia
  Então a economia é R$ 200

Cenário: Cotação com uma só proposta
  Dado uma cotação concluída com uma única proposta
  Quando o painel calcula a economia
  Então ela não entra no cálculo

Cenário: Sem sessão
  Dado uma chamada sem token válido
  Quando chama "getAnalytics"
  Então recebe "Sessão inválida ou expirada. Faça login novamente."

Cenário: Exportar CSV
  Dado o relatório "SLA" e o formato "CSV"
  Quando o usuário gera o arquivo
  Então baixa "vprequisicoes-sla-<data>.csv" com BOM e valores entre aspas

Cenário: Drill-down de gargalo
  Dado um gargalo do ticket "M1-000123"
  Quando o usuário clica nele
  Então vai a "/movimentacoes?ticket=M1-000123"

Cenário: Falha de carga
  Dado uma falha na primeira carga
  Quando a tela não recebe dados
  Então vê "Não foi possível carregar as métricas." e o botão "Tentar novamente"
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| KPIs, SLA por etapa, filtros e comparação | Must | Razão de existir do painel |
| Gargalos e classificação das abertas | Must | Ação operacional sobre pedidos parados |
| Aprovações por alçada (cartão e pacote) | Should | Gestão de alçadas; já tem teste |
| Qualidade, eficiência, compradores, gasto, economia | Should | Visão gerencial |
| "Hoje", feed e atualização de 60 s | Should | Acompanhamento; há alternativa (recarregar) |
| Drill-down e exportação | Could | Conveniência |
| Verificação de papel no servidor | Must (lacuna) | Dados da empresa inteira para qualquer logado |

> Prioridade inferida por posição no painel e por regras do código. 🟡

## Lacunas (🔴) para validação humana

1. **Acesso sem papel (RN-01, RN-02):** qualquer usuário autenticado vê, pela URL ou pela chamada direta, indicadores e valores financeiros de toda a empresa. A restrição é só o menu. Quem deve ver?
2. **Filtro de módulo sem lista fechada (RN-03):** o texto vai à consulta sem codificação; um valor com `&` pode acrescentar parâmetros. Validar `M1` a `M6` ou `Todos`.
3. **Tetos silenciosos (RN-44, RN-45):** 5 000 eventos de auditoria é pouco para o histórico; métricas de etapa e gargalos podem estar subestimados sem aviso. Qual o volume real e o horizonte desejado?
4. **Primeiro evento de cada ação (RN-16):** ciclos repetidos não contam; o tempo medido de etapas com devolução ou reenvio pode ser menor que o real.
5. **Duas definições de "aprovações por alçada" (RN-26 a RN-28):** o gráfico e o cartão podem mostrar números diferentes. Unificar?
6. **Metas duplicadas (RN-23):** `STAGE_TARGETS` e o SQL de SLA; qual é a fonte da verdade e como evitar divergência?
7. **Bases de tempo diferentes (RN-08, RN-13):** fuso do servidor no pacote e Brasília no cartão; criação versus evento nos KPIs.
8. **Etapa "COTAÇÃO" mistura `ABERTO` e `COTAÇÃO` (RN-17):** o tempo parado esperando o cotador pegar e o de cotar contam juntos. É a intenção?
9. **"Valor aprovado hoje" sem filtro de módulo (RN-38):** destoa do resto da tela com o filtro ativo.
10. **Nomes como chave (RN-32, RN-35):** compradores e fornecedores com o mesmo nome se fundem; sem identificador estável.
11. **Economia só com duas ou mais propostas (RN-34):** compras diretas e itens por cotação de itens/viagem (`QUOTATION_ITEMS`, `QUOTATION_TRIP`) ficam de fora? Não verifiquei como essas cotações gravam `quotation_suppliers`.
12. **"Excel" é texto com tabulação (RN-42):** abre mas sem formatação e com aviso do Excel; trocar por `.xlsx` ou renomear?
13. **Falhas silenciosas (RN-40, RN-42):** recarga de 60 s e exportação sem tratamento de erro.
14. **Custo de atualizar a cada 60 s (NFR):** cada aba aberta refaz sete consultas pesadas; considerar cache no servidor.
15. **Testes:** nenhum para `getAnalytics`, `stageInstances`, `currentStageInfo`, finanças nem a tela.
16. **Cobertura:** li `analytics.tsx` por amostragem (cerca de metade das 1 898 linhas); não conferi cada gráfico, os cartões de qualidade e eficiência na tela, os mapas de rótulos do feed por inteiro, nem a composição exata de cada aba (RN-43).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/analytics/api.ts` | `STAGE_TARGETS`, `stageInstances`, `currentStageInfo`, `percentile`, `periodStart`, `getAnalytics`, `getApprovalsByLevel` | 🟢 |
| `src/features/analytics/approvals-by-level.ts` | `brtRange`, `aggregateApprovalsByLevel` | 🟢 |
| `src/features/analytics/__tests__/approvals-by-level.test.ts` | 8 casos (`brtRange`, agregação) | 🟡 (só os nomes dos casos) |
| `src/routes/analytics.tsx` | `AnalyticsPage`, `ApprovalsByLevelCard`, `SLAGauge`, `DeltaLine`, `datePreset`, exportação, mapa `FEED_META` | 🟡 (por amostragem) |
| `src/components/app-sidebar.tsx` | visibilidade do item "Analytics" | 🟢 |
