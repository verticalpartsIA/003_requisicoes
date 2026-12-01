# Matriz de permissões — VPRequisições

> Detetive · Fontes: `database/002,004,005,007,010,016,025,031,033,036`, `access-guard.tsx`, `features/*/api.ts`
> ✅ permitido · ⛔ negado · ◐ condicional · ❓ não confirmado · 🟢/🟡/🔴 confiança
> O RLS efetivo em **produção** não foi consultado (várias correções foram aplicadas direto no banco — ver ADR-016); esta matriz reflete o **repositório**.

## 1. Papéis

`admin`, `solicitante`, `comprador`, `cotador` (032), `aprovador` (com `approval_tier` 1–3), `almoxarife`, `expedicao` (034). Um usuário pode acumular papéis. Sem papel, a sidebar mostra "Sem papel definido" e nenhum módulo. 🟢

## 2. Telas (front — apenas UX, `AccessGuard`)

| Rota | admin | solicitante | comprador | cotador | aprovador | almoxarife | expedicao |
|---|---|---|---|---|---|---|---|
| M1–M7 (criar) | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ 🟡 (basta ter algum papel) |
| `/quoting` | ✅ | ⛔ | ✅ | ✅ | ⛔ | ⛔ | ⛔ |
| `/approval` | ◐ 🟡 (guard exige `aprovador`; admin decide GESTOR) | ◐ (gestor/aprovador designado) | ⛔ | ⛔ | ✅ | ⛔ | ⛔ |
| `/purchasing` | ✅ | ⛔ | ✅ | ⛔ | ⛔ | ⛔ | ⛔ |
| `/receipt` | ✅ | ⛔ | ⛔ | ⛔ | ⛔ | ✅ | ⛔ |
| `/admin` | ✅ 🟡 | ⛔ | ⛔ | ⛔ | ⛔ | ⛔ | ⛔ |
| `/analytics`, `/logs`, `/movimentacoes` | ✅ | ✅ 🟡 | ✅ | ✅ | ✅ | ✅ | ✅ (sem guard visto) |
| `/comando` (painel M7) | ❓ | ❓ | ❓ | ❓ | ❓ | ❓ | ❓ |
| `/pedido-comando/$token`, `/aprovar/$token` | público por token (sem login) 🟢 |

## 3. Dados (RLS, caminho browser) 🟢 salvo nota

| Tabela / ação | Regra |
|---|---|
| `requisitions` SELECT | dono (`created_by`/`requester_profile_id`) **ou** admin/comprador/cotador/aprovador/almoxarife (033). `solicitante` e `expedicao` só veem as próprias |
| `requisitions` INSERT | qualquer autenticado (`requisitions_insert_authenticated`, 005 — substituiu o `created_by = auth.uid()` da 002) |
| `requisitions` UPDATE | dono em `RASCUNHO/ABERTO/REJEITADO`; admin/comprador em `ABERTO/COTAÇÃO/COMPRA/RECEBIMENTO`; admin/aprovador em `APROVAÇÃO/REJEITADO`; admin/almoxarife em `RECEBIMENTO`; cotador (033, `requisitions_update_cotador`) 🟡 estados exatos não lidos |
| `quotations`, `quotation_suppliers` | ALL para admin/comprador/cotador; SELECT para quem vê a requisição |
| `approvals` INSERT | admin/comprador/cotador |
| `approvals` UPDATE | aprovador com tier ≥ nível (ou admin) enquanto `pending`; comprador/admin só `approved→pending` (025) e `rejected→pending` (aplicado direto em produção, 593f95f 🟡 não está em `database/`) |
| `approval_items`, `requisition_items` | policies `select/insert/update` (007) — corpos não lidos 🟡 |
| `purchases` | ALL para admin/comprador |
| `receipts` | ALL para admin/almoxarife |
| `audit_logs` INSERT | **qualquer autenticado** (005, `with check (auth.uid() is not null)`); trigger preenche `actor_id`/`actor_name` se vazios — o cliente pode informar o próprio `actor_name` ⚠️ |
| `audit_logs` SELECT | `audit_logs_select_authorized` (002) 🟡 conforme visibilidade da requisição |
| `profiles` | SELECT/UPDATE do próprio ou admin (002) |
| `user_roles` | SELECT próprio ou admin; INSERT/UPDATE/DELETE só admin (`user_roles_manage_admin`) |
| `settings` | SELECT autenticado; escrita só admin (alçadas) |
| `department_managers` | admin ALL; gestor lê as próprias linhas (010) |
| `approval_quick_links`, `sla_notifications`(escrita), `central_eventos_outbox` | sem policy de escrita; só service-role / funções `SECURITY DEFINER` |
| `omie_purchase_lot_config` | SELECT autenticado; escrita por compradores (020) |
| Storage `travel-docs`, `requisition-pdfs` | upload/leitura para qualquer autenticado (008/012) |

## 4. Server functions (service-role — sem RLS)

| Função | Quem pode (de fato) | Garantia |
|---|---|---|
| `setUserActive`, `deleteUserAccount` | admin | token verificado + `assertIsAdmin` 🟢 |
| `deleteRequisition` | admin | idem 🟢 |
| `listAllGestorPending` | admin | idem 🟢 |
| `getManagerScope`, `listGestorQueue` | qualquer autenticado (resultado filtrado pelo próprio id) | token 🟢 |
| `gestorApprove/Reject` | aprovador designado, admin ou gestor do depto (se sem aprovador) | `assertCanDecide` 🟢 |
| `getAnalytics`, `getApprovalsByLevel`, `getLogsOverview` | **qualquer autenticado** | só `verifyAccessToken` ⚠️ (sem checagem de papel) |
| `updateRequisition` | **qualquer chamador** | **sem verificação** ⚠️ (inclui edição de ticket alheio e de qualquer status) |
| `saveQuotationSuppliers/Proposals`, `finalizeQuotation` | **qualquer chamador** | **sem verificação** ⚠️ |
| `criarRequisicaoCompraOmie`, `validateOmie*`, `getOmie*`, `listOmieActiveStock` | **qualquer chamador** | **sem verificação** ⚠️ (inclui escrita no Omie) |
| `notifyWhatsappStage`, `notifyVpClickStage` | **qualquer chamador** | sem verificação (efeito: mensagens/tarefas) ⚠️ |
| `enviarWhatsAppComando` | **qualquer chamador** | sem verificação; destinatário e texto livres ⚠️ |
| `getPedidoPublico`, `enviarRespostasPublico`, `uploadAnexoPublico`, `removerAnexoPublico` | portador do token do pedido | token ≥ 10 chars, expiração, status 🟢 |
| `getQuickApproval`, `decideQuickApproval` | portador do link | hash SHA-256, uso único, 24 h, alçada do dono 🟢 |
| Funções de servidor **sem uso** (approvals/purchases/receipts/dashboard/…) | — | mesma exposição, mas sem chamador no app 🟢 |

RPC no banco: `decide_approval_items` (`SECURITY INVOKER` → RLS vale), `quick_decide_approval` (`SECURITY DEFINER`, EXECUTE só `service_role`) 🟢.

## 5. Decisão de gestor — quem decide a etapa `GESTOR`

1. aprovador designado do solicitante (`requisitions.approver_id`, carimbado na criação);
2. `admin`;
3. **somente se não houver aprovador designado**: gestor do departamento (`department_managers`, igualdade exata de texto).
O solicitante pode decidir a própria requisição se for o aprovador designado ou gestor do próprio departamento (relatório 2026-08-18, "autoaprovação por departamento") 🟡 — regra deliberada ou brecha? **Confirmar com o negócio (🔴 L-neg-1).**

## 6. Observações de risco (para ADR/issue)
- O papel `expedicao` e `solicitante` aparecem em avisos e RLS mas não há `AccessGuard` para eles.
- O `AccessGuard` é só front-end; as rotas `analytics`/`logs`/`movimentacoes` não mostraram guard nas leituras feitas 🟡.
- `audit_logs` aceita escrita de qualquer autenticado e alimenta **estado e SLA**: um usuário pode forjar `GESTOR_APPROVED`/`APPROVAL_REQUESTED` para mudar a contagem de SLA ou a elegibilidade de reabertura 🟡.
