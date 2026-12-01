# aprovacao, Tarefas de Implementação

> Sequência executável para reimplementar a unit V3 (Aprovação por alçada) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.
> A ciência do gestor (`GestorSection`, `AguardandoGestorSection`) é da unit `gestor-departamento`.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `approvals` (`requisition_id` único), `approval_items`, `requisition_items`, `quotations`, `quotation_suppliers`, `audit_logs`, `user_roles` (com `approval_tier`), `settings`
- [ ] Papéis `admin`, `aprovador`, `comprador`, `cotador` e as funções `private.has_role` e `private.has_any_role` (unit `autenticacao-e-papeis`)
- [ ] Trigger `audit_logs_set_actor` (`public.set_audit_actor`, migração `002`)
- [ ] `getApprovalLevelForValue`, `approvalLevelLabels`, `DEFAULT_TIER_THRESHOLDS` e `getTierThresholds` (unit `administracao`)
- [ ] Clients de notificação `vpclick` (`V3_approved`, `V3_rejected`) e `whatsapp` (`COMPRA_APROVADA`, `REQUISITANTE_APROVADO_FINANCEIRO`, `REQUISITANTE_APROVADO_PARCIAL`, `REQUISITANTE_REPROVADO_FINANCEIRO`) e `partialApprovalItemLabel`
- [ ] `getOmieProductCostClient` (unit `estoque-omie`), `getM5SummaryItems` (unit `requisicoes-m5-frete`)
- [ ] `getManagerScopeClient` (unit `gestor-departamento`), `AccessGuard`, `useAuth`
- [ ] Variáveis de servidor: `SUPABASE_SERVICE_ROLE_KEY` e `VITE_SUPABASE_URL` (para o link rápido)
- [ ] Componentes de UI: `Card`, `Badge`, `Button`, `Input`, `Select`, `Dialog`, `AlertDialog`, `Textarea`, `Label`, `Checkbox`

## Tarefas

### Banco e funções

- [ ] T-01, Coluna `user_roles.approval_tier` (1 a 3) e função `private.can_approve_level(target_level)` (`admin` ou aprovador com tier maior ou igual ao nível)
  - Origem no legado: `database/004_approval_tiers_and_admin.sql`
  - Critério de pronto: `admin` aprova qualquer nível; aprovador de tier 2 aprova 1 e 2, não 3
  - Confiança: 🟢

- [ ] T-02, Política `approvals_update_aprovador` (`decision = pending` e `can_approve_level`) e `requisitions_update_aprovador` (`APROVAÇÃO` e `REJEITADO`)
  - Origem no legado: `004:25-37`, `002:242-252`
  - Critério de pronto: aprovador sem alçada não altera a aprovação; decidida não muda de novo
  - Confiança: 🟢

- [ ] T-03, Reabertura por correção de preço: política `approvals_reopen_comprador` e trigger `enforce_approvals_reopen_transition`
  - Origem no legado: `database/025_reopen_quotation_correction.sql`
  - Critério de pronto: mudar valor, nível ou decisão de uma aprovação decidida sem voltar a `pending` falha
  - Confiança: 🟢

- [ ] T-04, Função `decide_approval_items(p_approval_id, p_decisions, p_notes)` (`SECURITY INVOKER`, `FOR UPDATE` na aprovação e na requisição, todas as validações da RN-15, auditoria com `decisions` e contagens), com `GRANT` só a `authenticated`
  - Origem no legado: `database/031_decide_approval_items_atomic.sql`
  - Critério de pronto: cada mensagem de erro e cada transição da RN-15 reproduzida; falha em qualquer passo desfaz tudo
  - Confiança: 🟢

- [ ] T-05, Tabela `approval_quick_links` (`token_hash` único, `approval_id`, `approver_id`, `expires_at`, `used_at`, `used_decision`), RLS ligado sem política e `REVOKE ALL` de `anon` e `authenticated`
  - Origem no legado: `database/036_approval_quick_links.sql`
  - Critério de pronto: nenhum papel além do service role lê ou escreve a tabela
  - Confiança: 🟢

- [ ] T-06, Função `quick_decide_approval(p_token_hash, p_decision, p_notes)` (`SECURITY DEFINER`, `EXECUTE` só para `service_role`): trava link e aprovação, valida uso e prazo, revalida a alçada do dono do link, exige a requisição em `APROVAÇÃO`, exige motivo ao reprovar, decide todos os itens, grava aprovação, requisição e auditoria (`actor_id`, `actor_name`, `via: whatsapp_quick_link`) e marca o link usado; mensagem de prazo "validade de 24 horas"
  - Origem no legado: `036`, `038`
  - Critério de pronto: RN-26; `anon` e `authenticated` não conseguem chamá-la
  - Confiança: 🟢

- [ ] T-07, Trigger `audit_logs_set_actor` (`BEFORE INSERT`): preenche `actor_id` (`auth.uid()`) e `actor_name` quando nulos
  - Origem no legado: `database/002_auth_roles_rls.sql:119-151`
  - Critério de pronto: toda auditoria gravada com sessão traz o ator
  - Confiança: 🟢

### Fila e página

- [ ] T-08, Criar a rota `/approval` com `validateSearch` (`req`), título "V3 Aprovação — VPRequisições", carga dos limites de alçada (falha silenciosa), da fila e do escopo do gestor, e a regra de acesso (`admin`, `aprovador` ou gestor; senão "Acesso restrito")
  - Origem no legado: `approval.tsx:91-105`, `:669-698`, `:765-774`, `:1077-1091`
  - Critério de pronto: RN-01 e RN-02; o `admin` entra
  - Confiança: 🟢

- [ ] T-09, `listPendingApprovalsClient`: papéis do usuário, aprovações `pending` por criação, filtro por alçada (`admin` tudo; aprovador nível ≤ maior tier), requisições em `APROVAÇÃO`, cotações, fornecedores, `approval_items` e `requisition_items`; `m1Products` a partir de `module_data.items`
  - Origem no legado: `client.ts:27-230`
  - Critério de pronto: RN-03 a RN-05 e RN-20
  - Confiança: 🟢

- [ ] T-10, Cartões por nível, filtros (busca, módulo M1 a M6, alçada), card de cada aprovação (nível, requisitante, vencedor, valor, critério, fornecedores) e atalho para `/movimentacoes?ticket=`
  - Origem no legado: `approval.tsx:1095-1300`
  - Critério de pronto: RN-06; mensagens de fila vazia
  - Confiança: 🟢

- [ ] T-11, **Mostrar ao aprovador de nível menor que há pendências de níveis maiores** (melhoria): contar os níveis sobre a fila sem o corte de alçada, ou indicar "N aguardando aprovador de nível maior"
  - Origem no legado: `client.ts:56-57`, `approval.tsx:1145-1159`
  - Critério de pronto: o aprovador de nível 1 não vê "0" quando há pendências de nível 2 e 3
  - Confiança: 🟡 (depende de decisão)

- [ ] T-12, **Avisar aprovador sem `approval_tier`** (melhoria): em vez de fila vazia, mensagem "Seu papel de aprovador está sem nível de alçada; fale com o administrador"
  - Origem no legado: `client.ts:35-41` (RN-03)
  - Critério de pronto: aprovador sem tier vê o aviso
  - Confiança: 🟡

- [ ] T-13, Diálogo da decisão: nível, justificativa do requisitante, resumo de M5, critério de vitória, fornecedores e campo de justificativa; deep-link `?req=` abre o diálogo e avisa "Esse item não está mais disponível — provavelmente já foi decidido." quando não achar nas duas filas
  - Origem no legado: `approval.tsx:776-817`, `:1310-1760`
  - Critério de pronto: RN-01 e RN-08
  - Confiança: 🟢

- [ ] T-14, Custo Omie ao vivo (só M1): uma consulta por código ao abrir o ticket, estados `loading`, `ok` e `error`, textos "Custo médio", "Sem histórico de compra na Omie", "Produto não encontrado no Omie"
  - Origem no legado: `approval.tsx:714-755`, `:1355-1395`
  - Critério de pronto: RN-19; erro de um produto não bloqueia a decisão
  - Confiança: 🟢

### Decisão do ticket inteiro

- [ ] T-15, `approveRequisitionClient` e `rejectRequisitionClient`: atualizar `approvals` (decisão, justificativa, `decided_at`, `approver_id`), a requisição (`COMPRA` ou `REJEITADO`) e gravar `APPROVAL_GRANTED` ou `APPROVAL_REJECTED`; reprovar exige justificativa na tela
  - Origem no legado: `client.ts:140-228`, `approval.tsx:819-903`
  - Critério de pronto: RN-09 a RN-12
  - Confiança: 🟢

- [ ] T-16, **Mover a decisão do ticket inteiro para uma função no banco** (correção): `decide_approval(p_approval_id, p_decision, p_notes)` transacional, `SECURITY INVOKER`, com as mesmas validações do `decide_approval_items` (sessão, `pending`, alçada, requisição em `APROVAÇÃO`, motivo ao reprovar, contagem de linhas) e a auditoria dentro
  - Origem no legado: `client.ts:140-228` (RN-11; Lacunas 6 e 7); modelo em `031`
  - Critério de pronto: falha em qualquer passo desfaz tudo; segundo aprovador simultâneo recebe "…já foi decidida por outra pessoa"; nunca existe aprovação `approved` com a requisição em `APROVAÇÃO`
  - Confiança: 🟡 (depende de decisão)

- [ ] T-17, Notificações do ticket inteiro: VP Click `V3_approved`/`V3_rejected`; WhatsApp `COMPRA_APROVADA`, `REQUISITANTE_APROVADO_FINANCEIRO` e `REQUISITANTE_REPROVADO_FINANCEIRO` (com o motivo), todas `.catch(console.warn)`
  - Origem no legado: `approval.tsx:827-893`
  - Critério de pronto: RN-12; falha de aviso não desfaz a decisão
  - Confiança: 🟢

### Decisão por item

- [ ] T-18, Funções puras `applyDecision`, `summarizeDecisions` e `distinctSuppliers`
  - Origem no legado: `src/features/approvals/item-decisions.ts`
  - Critério de pronto: os 8 testes existentes passam
  - Confiança: 🟢

- [ ] T-19, Tela por item: decisão individual, filtro por fornecedor, marcação de itens, "Aprovar todos"/"Reprovar todos" (ou "…do filtro"), "Aprovar"/"Reprovar" sobre os marcados, resumo e `AlertDialog` de confirmação; "Confirmar" só com todos decididos e motivo quando há reprovado
  - Origem no legado: `approval.tsx:905-1075`, `:1420-1665`
  - Critério de pronto: RN-13 e RN-14
  - Confiança: 🟢

- [ ] T-20, `decideItemsClient` chama o RPC `decide_approval_items` e devolve as contagens e o novo status; avisos do resultado (aprovação total, parcial com `REQUISITANTE_APROVADO_PARCIAL`, rejeição total)
  - Origem no legado: `client.ts:260-297`, `approval.tsx:931-1012`
  - Critério de pronto: RN-15 e RN-18
  - Confiança: 🟢

- [ ] T-21, **Gravar o total aprovado** (correção): depois de itens reprovados, `approvals.total_value` passa a refletir a soma dos itens aprovados (ou uma coluna `approved_value`), e o nível é reavaliado só para informação
  - Origem no legado: `031` (RN-17; Lacuna 4)
  - Critério de pronto: a Compra e os relatórios leem o valor aprovado; o valor da cotação continua guardado
  - Confiança: 🟡 (depende de decisão)

- [ ] T-22, **Observação por item** (melhoria): gravar a justificativa só nos itens reprovados (ou permitir uma por item), em vez de copiá-la para todos
  - Origem no legado: `031` (RN-16; Lacuna 5)
  - Critério de pronto: um item aprovado não traz o motivo de reprovação de outro
  - Confiança: 🟡

### Link rápido

- [ ] T-23, `hashQuickToken` (SHA-256 em hex), `createApprovalQuickLink` (32 bytes `base64url`, grava só o hash, validade de 24 h) e `QUICK_LINK_TTL_HOURS`, em arquivo só de servidor
  - Origem no legado: `src/features/approvals/quick-link.server.ts`
  - Critério de pronto: os 3 testes existentes passam; o token em claro nunca vai ao banco
  - Confiança: 🟢

- [ ] T-24, `getQuickApproval`: prévia sem consumir o link, com os estados `invalid`, `used`, `expired`, `decided`, `not_pending`, `ok` e as mensagens da RN-25; mostra nível, total, justificativa, contagem de itens e vencedores
  - Origem no legado: `quick-link.ts:36-110`
  - Critério de pronto: RN-24 e RN-25
  - Confiança: 🟢

- [ ] T-25, `decideQuickApproval`: chamar `quick_decide_approval` com a chave de serviço, repassando o erro de negócio em português; devolver `newStatus`, `ticketNumber`, `requisitionId`
  - Origem no legado: `quick-link.ts:111-162`
  - Critério de pronto: RN-26 e RN-29
  - Confiança: 🟢

- [ ] T-26, Página `/aprovar/$token`: prévia, motivo obrigatório ao reprovar (até 1000), botões, resultado, link `/approval?req=` para a decisão parcial; liberar a rota pública em `__root.tsx`; avisos do fluxo logado depois da decisão
  - Origem no legado: `aprovar.$token.tsx`, `__root.tsx` (`/aprovar/`)
  - Critério de pronto: RN-24, RN-28
  - Confiança: 🟢

- [ ] T-27, Emissão do link na notificação `APROVACAO_PENDENTE`: um token por aprovador destinatário; texto com "vale 24h, uso único" e o link do sistema; cai no link do sistema se a emissão falhar
  - Origem no legado: `whatsapp/server.ts:318-352`
  - Critério de pronto: RN-21
  - Confiança: 🟢

- [ ] T-28, **Enviar o link a quem tem alçada** (correção): destinatários são os aprovadores com `approval_tier` **maior ou igual** ao nível (e, se definido, o `admin`), com o link vinculado a cada um
  - Origem no legado: `whatsapp/server.ts:134-139`, `:318-320` (RN-22; Lacuna 1)
  - Critério de pronto: um nível com aprovador só de tier maior ainda recebe o aviso
  - Confiança: 🟡 (depende de decisão)

- [ ] T-29, **Endurecer o link rápido** (melhoria de segurança): teto de valor para decidir por link, registro de aberturas e tentativas inválidas (IP, user-agent), limite de tentativas por IP, e mostrar a lista de itens antes de aprovar ou reprovar tudo
  - Origem no legado: `036`, `quick-link.ts:36-155` (Lacunas 2 e 3)
  - Critério de pronto: acima do teto, o link manda para `/approval?req=`; tentativas inválidas ficam registradas e limitadas
  - Confiança: 🟡 (depende de decisão)

- [ ] T-30, **Prévia que já avisa falta de alçada** (melhoria): `getQuickApproval` revalida a alçada do dono do link e devolve um estado próprio
  - Origem no legado: `quick-link.ts:48-110`, `036` (risco do `design.md`)
  - Critério de pronto: aprovador sem alçada atual vê a mensagem antes de preencher o motivo
  - Confiança: 🟡

### Segurança e dívida

- [ ] T-31, **Remover ou proteger `approveRequisition`, `rejectRequisition` e `listPendingApprovals`** (correção de segurança): apagar as três e a importação de tipos, ou exigir sessão e papel por token e gravar `approver_id`; mover os tipos para um módulo próprio
  - Origem no legado: `api.ts:95-298`, `approval.tsx:64` (Lacuna 8)
  - Critério de pronto: nenhuma server function de aprovação escreve sem sessão e alçada; `typecheck` e `lint` passam
  - Confiança: 🟡 (depende de decisão)

- [ ] T-32, **Segregação de funções** (decisão de produto): impedir que o solicitante, o cotador ou o comprador do ticket o aprove, e registrar a exceção do `admin`
  - Origem no legado: ausência (Lacunas 12 e 13)
  - Critério de pronto: regra registrada e validada no banco (`decide_approval*` e `quick_decide_approval`)
  - Confiança: 🟡 (depende de decisão)

- [ ] T-33, **Aviso de `REQUISITANTE_COTADO` só na primeira cotação** (melhoria): não reenviar nas reaprovações por correção de preço
  - Origem no legado: `whatsapp/server.ts:360-366`, `cotacao` RN-45
  - Critério de pronto: o requisitante recebe "foi cotada" uma vez; a correção gera aviso próprio
  - Confiança: 🟡

- [ ] T-34, **Aplicar a paginação e a leitura no servidor** (melhoria): a fila filtra por alçada no banco e pagina
  - Origem no legado: `client.ts:27-230`
  - Critério de pronto: a fila não carrega todas as aprovações do sistema para cada aprovador
  - Confiança: 🟡

## Tarefas de Teste

> Há testes de `item-decisions` (8 casos) e de `hashQuickToken` e do prazo do link (3 casos). Nada cobre `client.ts`, a rota nem as funções SQL. Os testes abaixo são novos, salvo indicação.

- [ ] TT-01, `applyDecision`, `summarizeDecisions` e `distinctSuppliers` (existentes em `item-decisions.test.ts`)
- [ ] TT-02, `hashQuickToken` e prazo de 24 h (existentes em `quick-link.server.test.ts`)
- [ ] TT-03, Fila: aprovador tier 2 vê níveis 1 e 2; `admin` vê tudo; aprovador sem tier vê nada; requisição fora de `APROVAÇÃO` é descartada
- [ ] TT-04, `approveRequisitionClient`: aprovação `approved` com `approver_id`, requisição `COMPRA`, `APPROVAL_GRANTED`; auditoria que falha não derruba; aprovador sem alçada não altera nada (hoje silencioso; muda com T-16)
- [ ] TT-05, `rejectRequisitionClient`: `rejected`, `REJEITADO`, `APPROVAL_REJECTED`; a justificativa só é exigida pela tela
- [ ] TT-06, SQL `decide_approval_items`: sessão expirada; aprovação já decidida; sem alçada; requisição fora de `APROVAÇÃO`; decisão faltando, repetida ou de item de outra aprovação; motivo ausente com item reprovado; aprovação parcial → `COMPRA`; todos reprovados → `REJEITADO`; falha no meio desfaz tudo
- [ ] TT-07, SQL `quick_decide_approval`: link inválido, usado, expirado, aprovação decidida, sem alçada, requisição fora de `APROVAÇÃO`, motivo ausente; decide todos os itens; marca o link usado; `anon` e `authenticated` não executam
- [ ] TT-08, `getQuickApproval`: cada estado e mensagem; abrir não consome o link; a prévia mostra itens e vencedores
- [ ] TT-09, `createApprovalQuickLink`: grava só o hash, validade de 24 h, token em claro de 43 caracteres `base64url`
- [ ] TT-10, Notificação `APROVACAO_PENDENTE`: nível calculado pelo valor; um token por aprovador; cai no link do sistema se a emissão falhar; destinatários por tier (hoje igual; muda com T-28)
- [ ] TT-11, Tela por item: "Confirmar" só com todos decididos e motivo quando há reprovado; "Aprovar todos do filtro" respeita o filtro; seleção zera depois do lote
- [ ] TT-12, Corrida no ticket inteiro: dois aprovadores simultâneos; o segundo é recusado (depende de T-16)
- [ ] TT-13, Total aprovado depois de reprovar itens (depende de T-21)
- [ ] TT-14, Prévia do link para aprovador que perdeu a alçada (depende de T-30)
- [ ] TT-15, Políticas: aprovador sem alçada não altera `approvals`; reabrir só `admin` e `comprador`; trigger recusa mudar valor sem voltar a `pending`
- [ ] TT-16, Deep-link `?req=`: abre a decisão; item inexistente avisa
- [ ] TT-17, Server functions de aprovação sem sessão são recusadas ou não existem (depende de T-31)
- [ ] TT-18, Segregação de funções (depende de T-32)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Procurar `approvals` decididas (`approved` ou `rejected`) com a requisição ainda em `APROVAÇÃO` (consequência de RN-11 e da falha entre as escritas)
  - Origem no legado: `client.ts:152-168`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-02, Procurar `approvals` com `decision = approved` e todos os `approval_items` `rejected`, ou `total_value` diferente da soma dos itens aprovados (consequência de RN-17)
  - Origem no legado: `031`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-03, Procurar `approver_id` nulo em aprovações decididas pelo ticket inteiro ou pelo link rápido (comparar com o que o app grava)
  - Origem no legado: `client.ts:152-168`, `036`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-04, Listar `approval_quick_links` não usados e vencidos, e os usados por aprovador; confirmar quantos links emitidos ficaram com o prazo de 4 h (anteriores à migração `038`)
  - Origem no legado: `036`, `038`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-05, Listar aprovadores (`user_roles.role = aprovador`) com `approval_tier` nulo
  - Origem no legado: `client.ts:35-41`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-06, Procurar requisições em `APROVAÇÃO` cuja aprovação tem `decision` diferente de `pending` (estado inconsistente, inverso do TM-01)
  - Origem no legado: `client.ts:140-228`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-07, Procurar `approval_items` com `notes` repetidas entre itens aprovados e reprovados (consequência de RN-16, antes de T-22)
  - Origem no legado: `031`
  - Confiança: 🟡

## Ordem Sugerida

1. T-01 a T-07: banco, funções e trigger.
2. T-08, T-09, T-10 e T-13: rota, fila e diálogo.
3. T-15 e T-17: decisão do ticket inteiro e avisos.
4. T-18 a T-20: decisão por item.
5. T-23 a T-27: link rápido de ponta a ponta.
6. T-14: custo Omie.
7. Segurança e atomicidade, logo depois do caminho mínimo: T-16, T-31 e T-29.
8. Por último, por dependerem de decisão: T-11, T-12, T-21, T-22, T-28, T-30, T-32, T-33 e T-34.

Bloqueios: T-02 e T-03 dependem de `autenticacao-e-papeis`; T-04 e T-06 de `cotacao` (que cria `approvals` e `approval_items`); T-08 e T-13 de `gestor-departamento` (`getManagerScopeClient`); T-14 de `estoque-omie`; T-17, T-20, T-27 e T-33 de `vpclick` e `whatsapp-sla-links-rapidos`; T-26 depende de `deploy-e-build` para a rota pública; a Compra (unit `compra`) consome o resultado de T-15, T-20 e T-25.

## Lacunas Pendentes (🔴)

1. **Link a quem tem tier maior e ao `admin` (T-28).**
2. **Link sem login e sem teto (T-29).**
3. **Decisão parcial só pela tela (T-29):** mostrar a lista de itens no link?
4. **Total não recalculado (T-21).**
5. **Observação em todos os itens (T-22).**
6. **Ticket inteiro sem transação (T-16).**
7. **Corrida no ticket inteiro (T-16).**
8. **Server functions sem sessão (T-31).**
9. **Aprovador sem tier (T-12).**
10. **Links anteriores à `038` (TM-04).**
11. **Limites de alçada na tela e na gravação:** a tela cai nos padrões em silêncio.
12. **Segregação: cotador que também aprova (T-32).**
13. **Segregação: solicitante que também aprova (T-32).**
14. **Trigger de ator:** resolvida; lido na migração `002`.
15. **Testes:** cobrir cliente, rota e SQL.
16. **Cobertura:** falta ler `approval.tsx:1300-1770` por inteiro, `aprovar.$token.tsx:100-264` por inteiro, as políticas de `SELECT` de `approvals` e `database/028`.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token, papel e alçada (`can_approve_level`) em `approveRequisition`/`rejectRequisition` e em `listPendingApprovals`.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-02 **(correção, P3)** — Ampliar os destinatários do `APROVACAO_PENDENTE` para `approval_tier >= nível` e `admin`, cada um com seu próprio link.
  - Origem: decisão do usuário em `questions.md` (P3); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
