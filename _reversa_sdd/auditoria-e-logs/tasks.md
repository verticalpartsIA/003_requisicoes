# auditoria-e-logs, Tarefas de Implementação

> Sequência executável para reimplementar a unit Auditoria e Logs (dicionário de ações + Monitor SLA `/logs`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabela `audit_logs` (`id`, `requisition_id` com `cascade`, `ticket_number`, `action`, `old_status`, `new_status`, `actor_id`, `actor_name`, `details` JSONB, `created_at`), RLS ativo e gatilho `set_audit_actor`. 🟢 (`database/001`, `002`)
- [ ] Tabelas `requisitions` (com `approver_id`, `module_data`), `profiles`, `user_roles`, `quotations` (`buyer_id`). 🟢
- [ ] `verifyAccessToken` (`lib/server-auth`), `getAccessToken` (`lib/auth-token-client`), `supabaseRest` com chave de serviço. 🟢
- [ ] `STAGE_TARGETS` (24/72/72/48/168 h) disponível; hoje vive em `features/analytics/api`. 🟢
- [ ] Todas as units de estágio gravando os eventos usados nos marcos: `GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `APPROVAL_REJECTED`, `PURCHASE_CONFIRMED`, `RECEIPT_REGISTERED`. 🟢

## Tarefas

### Dicionário de ações

- [ ] T-01, Criar `ACTION_INFO` com as 24 ações (rótulo e etapa opcional) e o tipo `ActionInfo`.
  - Origem no legado: `src/lib/audit-actions.ts:17-56`
  - Critério de pronto: cada ação do requirements (RN-01) tem o rótulo e a etapa do legado; `GESTOR_APPROVED` = "Ciência confirmada pelo gestor"; `APPROVAL_REQUESTED` e `QUOTATION_PRICE_CORRECTED` na etapa COTAÇÃO.
  - Confiança: 🟢

- [ ] T-02, Criar `actionLabel` (fallback: código com `_` trocado por espaço) e `actionStage` (fallback `GESTOR`).
  - Origem no legado: `audit-actions.ts:60-67`
  - Critério de pronto: ação desconhecida devolve o texto cru e a etapa `GESTOR`.
  - Confiança: 🟢

- [ ] T-03, Usar o dicionário como única fonte em timeline, Movimentações e PDF (sem cópias locais).
  - Origem no legado: `audit-actions.ts:1-9`; consumidores `features/logs/api.ts`, `routes/movimentacoes.tsx`, `features/pdf/template.ts`
  - Critério de pronto: busca no código não encontra outro mapa ação → rótulo.
  - Confiança: 🟡 (consumidores conferidos só por menção)

### Servidor: leitura e montagem

- [ ] T-04, Definir o contrato `LogsPayload` (`stageMetrics`, `bottlenecks`, `activeTickets`, `entries`, `ticketMeta`, `totalEntries`, `generatedAt`) e o `LogsEntry`.
  - Origem no legado: `features/logs/api.ts:65-128`
  - Critério de pronto: tipos exportados; a tela e o `/movimentacoes` compilam com eles.
  - Confiança: 🟢

- [ ] T-05, Criar a server function `getLogsOverview` (`POST`; `accessToken` não vazio; `entriesLimit` inteiro 1–2000, padrão 200) que valida o token.
  - Origem no legado: `api.ts:153-164`
  - Critério de pronto: sem token ou token inválido, falha; o limite fora da faixa é rejeitado.
  - Confiança: 🟢

- [ ] T-06, Ler em paralelo requisições, `audit_logs`, perfis, papéis, cotações e códigos M1 (`module_data->items`, `->>product_code`), com os tetos do legado.
  - Origem no legado: `api.ts:167-180`
  - Critério de pronto: seis leituras em `Promise.all`; tetos 10 000 / 5 000 / 1 000 / 5 000 / 10 000 / 10 000.
  - Confiança: 🟢

- [ ] T-07, Sintetizar o evento `REQUISITION_CREATED` para requisição sem nenhum evento (ator = solicitante, data = criação) e juntar à trilha ordenada por data decrescente.
  - Origem no legado: `api.ts:187-209`
  - Critério de pronto: requisição sem eventos aparece com "Requisição criada"; nada é gravado.
  - Confiança: 🟢

- [ ] T-08, Montar os índices (requisição por id e ticket, perfil por id e nome, comprador por requisição, papéis por usuário) e agrupar eventos por requisição em ordem cronológica.
  - Origem no legado: `api.ts:211-240`
  - Critério de pronto: evento sem `requisition_id` fica fora do agrupamento.
  - Confiança: 🟢

- [ ] T-09, Implementar `extractProductCodes` (itens com `product_code`, formato antigo na raiz, aparado, sem vazios, sem duplicados).
  - Origem no legado: `api.ts:130-135`; `__tests__/product-codes.test.ts`
  - Critério de pronto: os 3 casos do legado passam.
  - Confiança: 🟢

### Servidor: regras de SLA

- [ ] T-10, Calcular as médias por etapa (cinco marcos, primeiro evento de cada ação) com `avg` de uma casa, `count` e `status` (`>=` meta `breach`, `>=` 75 % `warning`).
  - Origem no legado: `api.ts:242-279`
  - Critério de pronto: APROVAÇÃO usa `APPROVAL_GRANTED` ou `APPROVAL_REJECTED`; COMPRA parte de `APPROVAL_GRANTED`; sem amostra: 0 / 0 / `ok`.
  - Confiança: 🟢

- [ ] T-11, Implementar `currentStageOf` (status → etapa e início, com queda para a criação) e `responsibleFor` (gestor, comprador, "Aprovador da alçada", "Almoxarifado").
  - Origem no legado: `api.ts:282-309`
  - Critério de pronto: `ABERTO` e `COTAÇÃO` viram COTAÇÃO; textos de substituição como no legado.
  - Confiança: 🟢

- [ ] T-12, Montar `activeTickets` (horas na etapa, horas totais, `slaPct` sobre 384 h, status por etapa e por ciclo) e `bottlenecks` (etapa acima da meta, escalonamento acima do dobro, recomendação por etapa), ordenados por `horas/meta`; gargalos cortados em 10.
  - Origem no legado: `api.ts:17-23`, `:142`, `:311-366`, `:423`
  - Critério de pronto: ticket 60 h em COMPRA: gargalo, +25 %, sem escalonamento; 150 h em COTAÇÃO: escalonamento.
  - Confiança: 🟢

- [ ] T-13, Montar a timeline: filtrar `VPCLICK_TASK_CREATED`, cortar em `entriesLimit`, calcular tempo desde o evento anterior (mínimo 0), etapa, status de SLA, ator ("Sistema" se ausente), papel (prioridade fixa), departamento e " — N fornecedores".
  - Origem no legado: `api.ts:144-151`, `:368-404`
  - Critério de pronto: `totalEntries` conta só os visíveis; papel fora da lista vira "—".
  - Confiança: 🟢

- [ ] T-14, Montar `ticketMeta` (uma entrada por requisição, com códigos de produto M1) e devolver o pacote com `generatedAt`.
  - Origem no legado: `api.ts:406-429`
  - Critério de pronto: `ticketMeta[ticket].productCodes` único e na ordem dos itens.
  - Confiança: 🟢

### Tela `/logs`

- [ ] T-15, Criar a rota `/logs` com título "Monitor SLA — VPRequisições" e o componente `LogsPage` (estado `overview`, `logsLoading`, filtro).
  - Origem no legado: `src/routes/logs.tsx:25-73`
  - Critério de pronto: rota abre e mostra o spinner na primeira carga.
  - Confiança: 🟢

- [ ] T-16, Carregar ao entrar e a cada 60 s em silêncio, com `entriesLimit: 1`, cancelando ao sair.
  - Origem no legado: `logs.tsx:75-99`
  - Critério de pronto: sem sessão não chama; ao sair, o intervalo é limpo.
  - Confiança: 🟢

- [ ] T-17, Desenhar os cinco cartões de média por etapa ("—" sem amostra, cor por status, "Excedido"/"Atenção").
  - Origem no legado: `logs.tsx:133-162`
  - Critério de pronto: cartão sem amostra mostra "—" e a meta.
  - Confiança: 🟢

- [ ] T-18, Desenhar a lista de gargalos (percentual acima da meta, selo de escalonamento, barra, responsável, desde quando, recomendação), clicável.
  - Origem no legado: `logs.tsx:164-241`
  - Critério de pronto: clique abre `/movimentacoes?ticket=<número>`.
  - Confiança: 🟢

- [ ] T-19, Desenhar a tabela de tickets ativos com filtro local (todos, no prazo, em risco, excedido), barras de SLA total e da etapa, responsável e status.
  - Origem no legado: `logs.tsx:243-402`
  - Critério de pronto: filtro não refaz a chamada; vazio mostra "Nenhum ticket ativo com esse filtro."
  - Confiança: 🟢

- [ ] T-20, Implementar `formatSla` ("X dias Yh"), `formatMetricAvg` ("Xd Yh") e `metricColor`.
  - Origem no legado: `logs.tsx:42-64`
  - Critério de pronto: 0 → "0h"; 48 → "2 dias"; 30 → "1 dia 6h"; média 30 → "1d 6h".
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01, `extractProductCodes` (os 3 casos existentes). 🟢
- [ ] TT-02, `actionLabel` e `actionStage`: ação mapeada, desconhecida, sem etapa. 🟡 (não existe no legado)
- [ ] TT-03, Cálculo de etapas: ticket com todos os marcos, ticket sem `GESTOR_APPROVED`, rejeição em vez de aprovação. 🟡
- [ ] TT-04, Gargalo e escalonamento nos limites (igual à meta, 75 %, dobro). 🟡
- [ ] TT-05, Evento de criação sintético: requisição sem eventos e com eventos. 🟡
- [ ] TT-06, Timeline: `VPCLICK_TASK_CREATED` oculto, `entriesLimit`, tempo desde o evento anterior, ator ausente. 🟡
- [ ] TT-07, Tela: filtro de status, clique abre Movimentações, spinner, atualização a cada 60 s (relógio simulado). 🟡
- [ ] TT-08, Servidor: token ausente ou inválido falha. 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-21 **(correção, prioritária)**, Exigir papel na server function e na rota `/logs` (hoje só o menu esconde, para `admin`).
  - Origem: RN-07 a RN-09; `api.ts:164`; `logs.tsx`
  - Critério de pronto: usuário sem o papel recebe recusa na função e vê "sem acesso" na rota.
  - Confiança: 🟡 · decisão: quais papéis (hoje só `admin`).

- [ ] T-22 **(correção, prioritária)**, Restringir a inserção em `audit_logs`: exigir que a requisição seja visível ao usuário e/ou que a ação seja conhecida; ou mover a gravação para uma função do banco.
  - Origem: RN-47; `database/002:358-364`
  - Critério de pronto: usuário comum não grava evento em requisição que não vê nem com ação inválida.
  - Confiança: 🟡 · decisão: gravar por função do banco (`security definer`) ou só reforçar a política. Cuidado: todos os fluxos que gravam hoje do navegador precisam continuar funcionando.

- [ ] T-23 **(correção)**, Tratar o teto de 5 000 eventos: ler só os eventos das requisições abertas, ou avisar quando atingir o teto, e não criar criação sintética para tickets cujo evento só ficou fora da janela.
  - Origem: RN-10, RN-11; `api.ts:172`, `:193-206`
  - Critério de pronto: ticket antigo com eventos fora da janela não ganha evento falso; ao cortar, o pacote traz indicador de truncamento.
  - Confiança: 🟡

- [ ] T-24 **(correção)**, Mostrar erro de carga no Monitor, com botão de tentar de novo, e exibir "atualizado em" usando `generatedAt`; avisar se os dados estão defasados.
  - Origem: RN-40, RN-43; `logs.tsx:87-91`
  - Critério de pronto: falha na primeira carga mostra mensagem e botão; falha em atualização mostra aviso sem apagar os dados.
  - Confiança: 🟢

- [ ] T-25 **(correção)**, Unificar os limiares de SLA (`>=` ou `>`; 75 %) numa só função usada por média, ticket e evento.
  - Origem: RN-20; `api.ts:273-275`, `:320`, `:325`, `:381`
  - Critério de pronto: mesmo valor de horas dá o mesmo status em todo lugar.
  - Confiança: 🟡 · decisão: qual regra vale.

- [ ] T-26 **(correção)**, Definir etapa explícita (ou "sem etapa") para `STATUS_CHANGED`, `NOTES_ADDED`, `VPCLICK_TASK_CREATED` em vez do padrão `GESTOR`; alinhar o comentário de `ActionInfo`.
  - Origem: RN-03; `audit-actions.ts:19-22`, `:65-67`
  - Critério de pronto: essas ações não usam a meta do Gestor nem aparecem no filtro de etapa.
  - Confiança: 🟡

- [ ] T-27 **(correção)**, Resolver o ator pelo `actor_id` (e usar o nome só como reserva); incluir o papel `gestor` em `ROLE_PRIORITY`/`ROLE_LABELS`.
  - Origem: RN-34, RN-35; `api.ts:144-151`, `:383-399`
  - Critério de pronto: dois usuários com o mesmo nome têm papéis certos; o gestor não aparece como "—".
  - Confiança: 🟡 (o enum `GESTOR` não está no repositório; ver `gestor-departamento`)

- [ ] T-28 **(melhoria)**, Mover `STAGE_TARGETS` para um módulo compartilhado (não de servidor de uma feature) e ligar a cópia do SQL (migração `035`) à mesma fonte ou a um teste de paridade.
  - Origem: RN-19; `api.ts:4`, `:142`; comentário de `analytics/api.ts:12-15`
  - Critério de pronto: uma só definição; teste falha se SQL e TypeScript divergirem.
  - Confiança: 🟡

- [ ] T-29 **(melhoria)**, Separar `ticketMeta` e a timeline do cálculo do monitor (funções distintas ou parâmetros) para não enviar 10 000 requisições a cada 60 s por usuário.
  - Origem: RN-38; `api.ts:410-419`; `logs.tsx:84`
  - Critério de pronto: o Monitor recebe só médias, ativos e gargalos; Movimentações pede `ticketMeta` à parte.
  - Confiança: 🟡

- [ ] T-30 **(melhoria)**, Teste que cruza as ações gravadas no código (`action: "..."`) com `ACTION_INFO`, falhando se houver ação sem mapa.
  - Origem: RN-06
  - Critério de pronto: ação nova sem rótulo quebra o teste.
  - Confiança: 🟡

- [ ] T-31 **(melhoria)**, Definir a retenção da trilha: trocar `on delete cascade` por impedimento ou arquivo, e registrar a exclusão de requisição.
  - Origem: RN-45; `database/001:170`
  - Critério de pronto: excluir requisição não apaga a trilha, ou a exclusão fica registrada.
  - Confiança: 🔴 · decisão de negócio e jurídica.

- [ ] T-32 **(melhoria)**, Dar período às médias (como o Analytics) ou documentar que são do histórico inteiro.
  - Origem: RN-17
  - Critério de pronto: Monitor e Analytics explicam por que os números diferem, ou passam a coincidir.
  - Confiança: 🟡

## Ordem sugerida

1. Dicionário (T-01 a T-03) e contrato (T-04), sem dependências.
2. Servidor: T-05 a T-09, depois T-10 a T-14 (T-10 e T-11 antes de T-12).
3. Tela T-15 a T-20, depois de T-14.
4. Testes TT-01 a TT-08 junto de cada bloco.
5. Correções: **T-21 e T-22 primeiro** (segurança). T-22 afeta todos os fluxos que gravam eventos; testar cada um. T-23, T-24, T-25 em seguida. T-26 e T-27 podem andar juntas. T-28 antes de mexer nas metas.
6. T-29 só depois de saber como o `/movimentacoes` usa `ticketMeta`.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Quais papéis veem o Monitor | T-21 | Negócio / admin |
| Gravar eventos por função do banco ou só endurecer a política | T-22 | Arquitetura |
| Regra única de limiar (`>=` ou `>`) e faixa de 75 % | T-25 | Negócio |
| Etapa das ações sem etapa | T-26 | Negócio |
| Política de retenção da trilha | T-31 | Negócio / jurídico |
| Se as médias devem ter período | T-32 | Negócio |

## Lacunas Pendentes (🔴)

- Ações realmente gravadas por cada fluxo (e o conteúdo de `details`) não foram enumeradas; o dicionário pode estar incompleto. Bloqueia T-30.
- Uso de `ticketMeta` e do dicionário em `routes/movimentacoes.tsx` e `features/pdf/template.ts` (outras units). Bloqueia T-03 e T-29.
- Cópia das metas em SQL (migração `035`) não relida. Bloqueia T-28.
- Volume real de `audit_logs` não medido; não se sabe se o teto de 5 000 já corta dados. Bloqueia a prioridade de T-23.
- Migração do enum `GESTOR` ausente do repositório (compartilhada com `gestor-departamento`). Afeta T-27.
