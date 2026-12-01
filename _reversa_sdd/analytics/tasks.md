# analytics, Tarefas de Implementação

> Sequência executável para reimplementar a unit Analytics (`/analytics`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `requisitions` (com `completed_at`), `approvals` (com `approval_level`, `total_value`, `decision`, `decided_at`), `quotations` (`started_at`, `completed_at`), `quotation_suppliers` (`price`, `is_winner`), `purchases` (`supplier_price`, `buyer_id`), `audit_logs`, `profiles`
- [ ] Eventos de trilha gravados pelas units dos estágios: `GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `APPROVAL_REJECTED`, `PURCHASE_CONFIRMED`, `RECEIPT_REGISTERED`, `REQUISITION_EDITED`
- [ ] `verifyAccessToken` (`lib/server-auth`), `getAccessToken` (`lib/auth-token-client`), `supabaseRest` com chave de serviço
- [ ] Rota `/movimentacoes` aceitando `?ticket=` e `?module=` (unit `movimentacoes`)
- [ ] Contexto `useAuth` (`session`); item "Analytics" no menu lateral para `admin`, `comprador` e `aprovador`
- [ ] Dependências: `recharts`, `jspdf`, `@tanstack/react-router`, `zod`; componentes de UI (`Card`, `Tabs`, `Select`, `Button`, `Dialog`, `Input`, `Label`, `Badge`, `ChartContainer`, `ChartTooltip`); `lucide-react`
- [ ] Variáveis de ambiente `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` definidas

## Tarefas

### Cálculo puro

- [ ] T-01, `STAGE_TARGETS` (24, 72, 72, 48, 168 h), `MODULE_META` (`M1` a `M6`, nomes e cores) e auxiliares `hoursBetween`, `round1`, `monthLabel`, `dayLabel`, `percentile` (posição `ceil(p/100 × n) − 1`, zero se vazio), `periodStart`
  - Origem no legado: `src/features/analytics/api.ts:16-186`
  - Critério de pronto: P95 de 20 valores é o 19º; `3m` volta três meses; período fora da lista cai em 12 meses
  - Confiança: 🟢

- [ ] T-02, `stageInstances(req, logs)`: instâncias GESTOR, COTAÇÃO, APROVAÇÃO (fim em `APPROVAL_GRANTED` ou, na falta, `APPROVAL_REJECTED`), COMPRA e RECEBIMENTO, usando o primeiro evento de cada ação
  - Origem no legado: `api.ts:189-226`
  - Critério de pronto: `GESTOR_APPROVED` em T0 e `APPROVAL_REQUESTED` 80 h depois geram COTAÇÃO de 80 h; sem `APPROVAL_GRANTED` não há instância de COMPRA
  - Confiança: 🟢

- [ ] T-03, `currentStageInfo(req, logs)`: `GESTOR`; `ABERTO` e `COTAÇÃO` como COTAÇÃO; `APROVAÇÃO`; `COMPRA`; `RECEBIMENTO`; outros status devolvem `null`; início cai na criação se faltar o evento
  - Origem no legado: `api.ts:229-259`
  - Critério de pronto: status `CONCLUÍDO` e `REJEITADO` devolvem `null`
  - Confiança: 🟢

- [ ] T-04, `brtRange(from, to)` e `aggregateApprovalsByLevel(rows, opts)`: janela em Brasília, só `approved` e `rejected`, decisão mais recente por requisição, filtro de módulo, nível 1 a 3, valor nulo vale zero, duas casas, totais
  - Origem no legado: `src/features/analytics/approvals-by-level.ts:23-104`
  - Critério de pronto: reprovada e depois aprovada conta uma vez, como aprovada; nível 4 é ignorado; os 8 casos do teste existente passam
  - Confiança: 🟢

### Servidor

- [ ] T-05, `getAnalytics` (`POST`; `accessToken`, `period`, `module` padrão `Todos`, `compare` padrão `none`): `verifyAccessToken`, janela e janela de comparação, sete consultas em paralelo com os tetos e sem filtro de data, mapas por id e por requisição (eventos invertidos para ordem crescente)
  - Origem no legado: `api.ts:261-356`
  - Critério de pronto: ticket criado antes do período, mas aprovado dentro dele, entra nas decisões e nas instâncias
  - Confiança: 🟢

- [ ] T-06, KPIs: total, ciclo médio em horas inteiras, conformidade de SLA (uma casa), taxa de aprovação por linha de decisão, variações (percentual para o total, diferença em horas para o ciclo, pontos para SLA e aprovação), nulo sem base
  - Origem no legado: `api.ts:358-420`, `:701-714`
  - Critério de pronto: 3 de 4 instâncias dentro da meta dá 75; base anterior zero dá variação nula
  - Confiança: 🟢

- [ ] T-07, Volume (dias no `30d`, meses nos demais), distribuição por módulo permitido, duração por etapa (média, mediana, P95, meta, amostras), SLA por módulo, tendência de 6 meses
  - Origem no legado: `api.ts:422-527`
  - Critério de pronto: `30d` traz 30 grupos; `12m` traz 12; etapa sem amostra traz zeros
  - Confiança: 🟢

- [ ] T-08, Abertas e gargalos: no prazo (até 75 % da meta), em risco, excedidas; gargalos ordenados por `horas/meta` e cortados em 8; contador de excedidas completo
  - Origem no legado: `api.ts:493-516`, `:735`
  - Critério de pronto: 60 h em APROVAÇÃO conta "em risco"; 100 h em COMPRA conta "excedida" e aparece com horas e meta
  - Confiança: 🟢

- [ ] T-09, Aprovações por alçada do pacote, qualidade (rejeitadas e canceladas pelo status atual das criadas na janela; editadas pelos eventos), eficiência (compras, cotações concluídas, horas médias de cotação)
  - Origem no legado: `api.ts:529-575`
  - Critério de pronto: cotação sem `started_at` fica fora da média de horas
  - Confiança: 🟢

- [ ] T-10, Compradores (agrupados pelo nome, cinco maiores por compras) e financeiro: total aprovado, total comprado, economia por cotação (maior preço − vencedor, só com vencedor e duas propostas com preço), série mensal (vazia no `30d`), gasto por módulo com percentual, cinco maiores fornecedores
  - Origem no legado: `api.ts:577-661`, `:725-734`
  - Critério de pronto: propostas de R$ 1.000 e R$ 800 com vencedor de R$ 800 dão economia de R$ 200; cotação de uma só proposta não entra
  - Confiança: 🟢

- [ ] T-11, Feed (20 eventos, sem `VPCLICK_TASK_CREATED`, filtro de módulo pelo módulo da requisição ou pelo prefixo do ticket) e `live` (requisições de hoje, valor aprovado hoje, gargalos ativos, SLA); `generatedAt`
  - Origem no legado: `api.ts:663-699`, `:738`
  - Critério de pronto: com filtro de módulo o feed só traz eventos desse módulo
  - Confiança: 🟢

- [ ] T-12, `getApprovalsByLevel` (`POST`; `from` e `to` no formato `aaaa-mm-dd`, regra `from <= to`, `module`): `approvals` decididas na janela (limite 10 000) e mapa `id → módulo` das requisições, agregação pela T-04
  - Origem no legado: `api.ts:742-775`
  - Critério de pronto: período invertido é recusado com "A data inicial deve ser anterior à final."
  - Confiança: 🟢

### Tela

- [ ] T-13, Rota `/analytics` com título "Analytics — VPRequisições", estado inicial (`3m`, `Todos`, sem comparação, aba Executivo), carga com `getAnalytics`, recarga silenciosa a cada 60 s por `fetchRef`, erro da primeira carga com "Tentar novamente"
  - Origem no legado: `src/routes/analytics.tsx:77-88`, `:501-559`, `:686-704`
  - Critério de pronto: mudar período, módulo ou comparação refaz a chamada; a recarga de 60 s não pisca a tela
  - Confiança: 🟢

- [ ] T-14, Cabeçalho: seletores de módulo (Todos, M1 a M6), período e comparação; botão "Exportar"; faixa de comparação com "Remover"; quatro abas; fileira de KPIs com `DeltaLine` (cor pela direção boa, invertida no tempo de ciclo) e cartão do total levando a `/movimentacoes`
  - Origem no legado: `analytics.tsx:175-203`, `:713-898`
  - Critério de pronto: aumento do ciclo aparece em vermelho; sem comparação mostra "no período selecionado"
  - Confiança: 🟢

- [ ] T-15, Aba Executivo: volume por módulo, medidor de SLA (95 % "Excelente", 85 % "Atenção", abaixo "Crítico"), distribuição por módulo com clique para `/movimentacoes?module=`, duração por etapa, SLA por módulo, aprovações por alçada, qualidade, eficiência e top compradores
  - Origem no legado: `analytics.tsx:137-173`, `:898-1295`
  - Critério de pronto: cada cartão mostra o estado vazio previsto quando não há dados
  - Confiança: 🟡 (lido por amostragem)

- [ ] T-16, Aba SLA: tendência de 6 meses, duração por estágio detalhada (média, mediana, P95 contra a meta) e gargalos ativos clicáveis para `/movimentacoes?ticket=`
  - Origem no legado: `analytics.tsx:1295-1430`
  - Critério de pronto: "Nenhum gargalo ativo." quando a lista vem vazia
  - Confiança: 🟡

- [ ] T-17, Aba Financeiro: economia mensal em cotações, gasto por módulo, top fornecedores, totais aprovado e comprado
  - Origem no legado: `analytics.tsx:1430-1550`
  - Critério de pronto: "Nenhuma cotação com múltiplas propostas no período" sem economia
  - Confiança: 🟡

- [ ] T-18, Aba Operacional: produtividade por comprador, métricas por estágio e gargalos
  - Origem no legado: `analytics.tsx:1550-1665`
  - Critério de pronto: "Nenhuma compra no período." sem compras
  - Confiança: 🟡

- [ ] T-19, `ApprovalsByLevelCard`: datas "De" e "Até", atalhos ("Este mês", "Mês passado", "Últimos 30 dias", "Este ano"), `requestId` para descartar respostas atrasadas, validação do período, tabela por nível com totais e a nota de rodapé
  - Origem no legado: `analytics.tsx:320-495`
  - Critério de pronto: data inicial depois da final mostra "Informe um período válido (data inicial até a final)." e não chama o servidor
  - Confiança: 🟢

- [ ] T-20, Bloco "Hoje" (requisições, valor aprovado, gargalos ativos em vermelho acima de 3, SLA em vermelho abaixo de 85 %, hora da última atualização) e feed de eventos com mapa de rótulos (`FEED_META`) e tempo relativo
  - Origem no legado: `analytics.tsx:212-320`, `:1665-1780`
  - Critério de pronto: ação desconhecida aparece com o código sem sublinhados; "Nenhum evento registrado ainda." sem eventos
  - Confiança: 🟡

- [ ] T-21, Exportação: diálogo com tipo de relatório (Executivo, SLA, Financeiro, Operacional) e formato (PDF, Excel, CSV); `buildRows` a partir dos dados na tela; PDF por `jsPDF` carregado sob demanda; CSV com BOM e aspas; "Excel" como texto separado por tabulação; nome `vprequisicoes-<relatório>-<data>`
  - Origem no legado: `analytics.tsx:579-684`, `:1784-1898`
  - Critério de pronto: o CSV do SLA baixa com cabeçalho `Estágio, Média (h), Mediana (h), P95 (h), Meta (h), Amostras`
  - Confiança: 🟢

### Testes

- [ ] T-22, Testes de `stageInstances` e `currentStageInfo` (cada etapa, ausência de eventos, `APPROVAL_REJECTED` como fim alternativo, ciclos repetidos)
  - Origem no legado: não existe (lacuna 15)
  - Critério de pronto: os cenários "Tempo da etapa de cotação", "Requisição em risco" e "Gargalo" passam
  - Confiança: 🔴

- [ ] T-23, Testes de `getAnalytics` com `supabaseRest` simulado: janelas e comparação, KPIs e variações, filtro de módulo, economia, feed, `live`, sem token
  - Origem no legado: não existe
  - Critério de pronto: cenários "Conformidade de SLA", "Comparação com o período anterior", "Economia em cotação" e "Sem sessão" passam
  - Confiança: 🔴

- [ ] T-24, Testes da tela com Testing Library: carga, estados vazios, comparação, drill-down, exportação CSV, falha da primeira carga, cartão por nível com período inválido
  - Origem no legado: não existe
  - Critério de pronto: os cenários de tela do `requirements.md` passam
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-25 **(correção)**, Exigir papel (`admin`, `comprador`, `aprovador`, ou o que for decidido) nas duas server functions e na rota (`AccessGuard`)
  - Origem no legado: `api.ts:274`, `:755`; `analytics.tsx:77-88` (lacuna 1, RN-01, RN-02)
  - Critério de pronto: usuário comum recebe recusa clara, pela tela e pela chamada direta
  - Confiança: 🔴

- [ ] T-26 **(correção)**, Validar `module` (`Todos` ou `M1` a `M6`, ou lista vinda de uma constante única) e codificar o valor na consulta
  - Origem no legado: `api.ts:266`, `:291` (lacuna 2, RN-03)
  - Critério de pronto: valor com `&` é recusado pela validação
  - Confiança: 🔴

- [ ] T-27 **(correção)**, Tratar os tetos: consultar só o necessário (filtro de data por tabela e por evento, índices), paginar quando passar do teto, ordenar as consultas sem `order` e avisar na tela quando houver truncamento
  - Origem no legado: `api.ts:309-327` (lacuna 3, RN-44, RN-45)
  - Critério de pronto: com mais de 5 000 eventos as métricas de etapa de tickets antigos continuam corretas, ou a tela avisa que estão incompletas
  - Confiança: 🔴

- [ ] T-28 **(correção)**, Unificar "aprovações por alçada": o pacote passa a usar `aggregateApprovalsByLevel` (ou o cartão passa a usar a mesma regra), com uma definição documentada
  - Origem no legado: `api.ts:530-537`, `approvals-by-level.ts` (lacuna 5, RN-26 a RN-28)
  - Critério de pronto: gráfico e cartão mostram o mesmo número para a mesma janela
  - Confiança: 🔴

- [ ] T-29 **(correção)**, Usar um só fuso (Brasília) em dias, meses e "hoje" do pacote, e uma só base (criação ou evento) declarada nos KPIs
  - Origem no legado: `api.ts:423-440`, `:681-682` (lacuna 7, RN-08, RN-13)
  - Critério de pronto: um evento às 23h30 de Brasília cai no dia certo mesmo com o servidor em UTC
  - Confiança: 🔴

- [ ] T-30 **(melhoria)**, Fonte única das metas de SLA (tabela de configuração lida por SQL e por código) no lugar de `STAGE_TARGETS` mais a migração `035`
  - Origem no legado: `api.ts:16-22`, migração `035` (lacuna 6, RN-23)
  - Critério de pronto: mudar a meta num lugar muda o painel e o aviso de SLA
  - Confiança: 🔴

- [ ] T-31 **(melhoria)**, Medir ciclos repetidos (cada devolução, reenvio ou reaprovação gera instância), e decidir se COTAÇÃO separa `ABERTO` (esperando o cotador) de `COTAÇÃO` (cotando)
  - Origem no legado: `api.ts:189-259` (lacunas 4 e 8, RN-16, RN-17)
  - Critério de pronto: etapa com devolução mostra o tempo somado real; regra de etapa decidida e testada
  - Confiança: 🔴

- [ ] T-32 **(melhoria)**, Agrupar compradores e fornecedores por identificador (`buyer_id`, fornecedor cadastrado) em vez do nome; aplicar o filtro de módulo ao "valor aprovado hoje"; incluir M7 (ou declarar que fica de fora)
  - Origem no legado: `api.ts:577-594`, `:651-661`, `:687-694`, `:24-31` (lacunas 9 e 10, RN-32, RN-35, RN-38)
  - Critério de pronto: dois compradores homônimos aparecem separados; o filtro vale para "hoje"
  - Confiança: 🔴

- [ ] T-33 **(melhoria)**, Cache curto no servidor (ou um resumo pré-calculado) para a atualização de 60 s; trocar `profiles.find` por mapa por id; remover `void reqIdsInWindow`
  - Origem no legado: `api.ts:578-582`, `:699`, `analytics.tsx:555-559` (lacuna 14)
  - Critério de pronto: várias abas abertas não multiplicam as sete consultas; o cálculo de compradores é linear
  - Confiança: 🟡

- [ ] T-34 **(melhoria)**, Exportação: gerar `.xlsx` de verdade (ou renomear a opção), tratar erros com aviso, ajustar colunas do PDF; aviso de falha também nas recarga silenciosa
  - Origem no legado: `analytics.tsx:538-542`, `:579-684` (lacunas 12 e 13, RN-40, RN-42)
  - Critério de pronto: a planilha abre sem aviso do Excel; falha de exportação mostra mensagem
  - Confiança: 🔴

- [ ] T-35 **(melhoria)**, Guardar filtros e aba na URL (`validateSearch`) para compartilhar e voltar ao mesmo estado
  - Origem no legado: `analytics.tsx:77-88`, `:504-511`
  - Critério de pronto: recarregar mantém período, módulo, comparação e aba
  - Confiança: 🟡

## Ordem sugerida

1. Cálculo puro: T-01 a T-04 (T-04 já tem teste e pode ser reaproveitado).
2. Servidor: T-05 a T-12, nessa ordem (T-05 antes de todas as demais do pacote).
3. Tela: T-13 e T-14, depois T-19 (cartão por nível, independente), depois T-15 a T-18, T-20 e T-21.
4. Testes: T-22 a T-24.
5. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-25 e T-26 primeiro (segurança); depois T-27 a T-35.

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1: quem pode ver o painel | T-13, T-25 |
| 2: filtro de módulo sem lista fechada | T-05, T-26 |
| 3: tetos silenciosos | T-05, T-27 |
| 4, 8: ciclos repetidos e etapa de cotação | T-02, T-03, T-31 |
| 5: duas definições de aprovações por alçada | T-09, T-12, T-28 |
| 6: metas duplicadas | T-01, T-30 |
| 7: fuso e base de tempo | T-06, T-07, T-29 |
| 9, 10: "hoje" sem módulo e nome como chave | T-10, T-11, T-32 |
| 11: economia e cotações de itens e viagem | T-10 |
| 12, 13: exportação e falhas silenciosas | T-13, T-21, T-34 |
| 14: custo da atualização de 60 s | T-13, T-33 |

## Lacunas Pendentes (🔴)

- Como as cotações de itens e de viagem gravam `quotation_suppliers` (afeta a economia e o gasto).
- Volume real de `audit_logs` e horizonte de histórico desejado.
- Metas oficiais de SLA e quem as mantém (código ou SQL).
- Leitura completa das quatro abas da tela, que ficou por amostragem.
