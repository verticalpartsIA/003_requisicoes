# aprovacao, Design Técnico

> Spec `design.md` da unit **V3 — Aprovação por alçada**: o COMO.
> Fontes lidas: `src/features/approvals/{client,item-decisions,quick-link,quick-link.server}.ts` e `api.ts` (`:1-100` e `:215-298`), `src/routes/approval.tsx` (`:1-1300` e o restante por amostragem de textos e botões), `src/routes/aprovar.$token.tsx` (`:1-100`, textos e botões do restante), `database/002` (trigger `set_audit_actor`), `004`, `025`, `031`, `036`, `038`, `src/features/whatsapp/server.ts` (`:134-139`, `:300-380`) e os testes da pasta `__tests__`.
> A ciência do gestor (`GestorSection`, `AguardandoGestorSection`) é da unit `gestor-departamento`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rotas

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/approval` | `src/routes/approval.tsx` | Sessão; `admin`, `aprovador` ou gestor | `validateSearch` aceita `req` (id da requisição); título "V3 Aprovação — VPRequisições" 🟢 (`:91-105`) |
| `/aprovar/$token` | `src/routes/aprovar.$token.tsx` | **Pública**, sem sessão | Liberada em `__root.tsx` (`currentPath.startsWith("/aprovar/")`); página mínima para celular 🟢 |

### Tipos principais 🟢

| Tipo | Campos |
|------|--------|
| `ApprovalRequestItem` | `requisitionId`, `approvalId`, `quotationId`, `id` (ticket), `title`, `module` (rótulo), `moduleCode`, `requesterName`, `requesterProfileId`, `requesterNotes`, `moduleData`, `totalValue`, `approvalLevel` (1 a 3), `winCriteria`, `suppliers[]`, `createdAt`, `travelItems?`, `m1Products?` (`api.ts:67-87`) |
| `ApprovalTravelItem` | `approvalItemId`, `itemId`, `itemType` (`voo`/`hotel`/`carro`/`produto`), `productCode`, `quantity`, `description`, `supplierName`, `price`, `decision`, `notes` |
| `ItemDecision` / `ItemDecisionMap` | `"approved"` \| `"rejected"`; mapa `approvalItemId → decisão` |
| `DecisionSummary` | `total`, `approved`, `rejected`, `pending`, `approvedValue`, `rejectedValue`, `allDecided` |
| `QuickApprovalPreview` | união: `status` `invalid`/`expired`/`used`/`decided`/`not_pending` com `message`, ou `ok` com `expiresAt`, `requisitionId`, `ticketNumber`, `title`, `module`, `requesterName`, `requesterProfileId`, `justification`, `totalValue`, `approvalLevel`, `itemCount`, `suppliers[]` |

### Funções do cliente (`client.ts`, `supabaseBrowser`, sob RLS) 🟢

| Símbolo | Efeito | Observação |
|---------|--------|------------|
| `listPendingApprovalsClient()` | Papéis do usuário (`user_roles`) → aprovações `pending` → filtra por alçada → requisições em `APROVAÇÃO` → cotações, fornecedores, `approval_items` e `requisition_items` | Admin vê tudo; aprovador, nível ≤ maior `approval_tier`; sem paginação |
| `approveRequisitionClient(approvalId, requisitionId, justification)` | `UPDATE approvals` (`approved`, `justification`, `decided_at`, `approver_id`) → `UPDATE requisitions` (`COMPRA`) → `INSERT audit_logs` `APPROVAL_GRANTED` | Falha da auditoria só `console.warn` |
| `rejectRequisitionClient(...)` | Idem, com `rejected`, `REJEITADO`, `APPROVAL_REJECTED` | A justificativa obrigatória só é exigida pela tela |
| `decideItemsClient(approvalId, _requisitionId, decisions, notes)` | `RPC decide_approval_items` | `_requisitionId` não é usado; devolve `{ approved_count, rejected_count, new_status }` |

### Funções puras (`item-decisions.ts`) 🟢

| Símbolo | Efeito |
|---------|--------|
| `applyDecision(current, ids, decision)` | Devolve um mapa novo com a decisão aplicada aos ids, preservando os demais |
| `summarizeDecisions(items, decisions)` | Contagens e valores; `allDecided` só se há itens e nenhum pendente |
| `distinctSuppliers(items)` | Fornecedores únicos, em ordem alfabética (`pt-BR`) |

### Server functions 🟢

| Função | Arquivo | Sessão | Uso |
|--------|---------|--------|-----|
| `getQuickApproval({ token })` | `quick-link.ts` | Não (token) | Página `/aprovar/<token>` |
| `decideQuickApproval({ token, decision, notes? })` | `quick-link.ts` | Não (token) | Página `/aprovar/<token>`; chama `quick_decide_approval` com a chave de serviço |
| `listPendingApprovals`, `approveRequisition`, `rejectRequisition` | `api.ts` | **Não** | **Sem chamador** (a rota importa só os tipos) |

Validação (zod): `token` de 20 a 200 caracteres; `decision` `approved`/`rejected`; `notes` até 1000. O `decisionSchema` de `api.ts` aceita `justification` até 1000. 🟢

### Funções de servidor internas (`quick-link.server.ts`) 🟢

| Símbolo | Efeito |
|---------|--------|
| `hashQuickToken(token)` | SHA-256 em hex (64 caracteres) |
| `createApprovalQuickLink(approvalId, approverId)` | Gera 32 bytes (`base64url`), grava só o hash, `expires_at = agora + QUICK_LINK_TTL_HOURS (24)`, devolve o token em claro |
| `QUICK_LINK_TTL_HOURS` | 24 |

Fica em arquivo à parte porque `node:crypto` quebraria o bundle do navegador, onde `quick-link.ts` também entra por causa dos `createServerFn`. 🟢

### Funções SQL 🟢

| Função | Segurança | Executável por | Entrada | Saída |
|--------|-----------|----------------|---------|-------|
| `private.can_approve_level(target_level)` | `SECURITY DEFINER`, estável | `authenticated` | nível | `admin` **ou** aprovador com `approval_tier ≥ nível` (de `auth.uid()`) |
| `public.decide_approval_items(p_approval_id, p_decisions jsonb, p_notes)` | `SECURITY INVOKER` | `authenticated` (revogado de `public` e `anon`) | `[{approval_item_id, decision}]` | `{approved_count, rejected_count, new_status}` |
| `public.quick_decide_approval(p_token_hash, p_decision, p_notes)` | `SECURITY DEFINER`, `search_path = public, private` | **só `service_role`** | hash, decisão, notas | `{new_status, ticket_number, requisition_id}` |
| `public.set_audit_actor()` (trigger `audit_logs_set_actor`, `BEFORE INSERT` em `audit_logs`) | `SECURITY DEFINER` | — | — | Preenche `actor_id` (`auth.uid()`) e `actor_name` (`profiles.full_name`) quando nulos |

### Modelo de dados 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `approvals` | `id`, `requisition_id` (`UNIQUE`), `quotation_id`, `approval_level` (1 a 3), `total_value`, `decision` (`pending`/`approved`/`rejected`), `justification`, `approver_id`, `decided_at` |
| `approval_items` | `id`, `approval_id`, `item_id`, `item_type`, `supplier_name`, `price`, `decision`, `notes`, `decided_at`, `UNIQUE (approval_id, item_id)` |
| `approval_quick_links` | `id`, `token_hash` (`UNIQUE`), `approval_id` (cascade), `approver_id` (cascade), `expires_at`, `used_at`, `used_decision` (`approved`/`rejected`), `created_at`; RLS ligado **sem política**, `REVOKE ALL` de `anon` e `authenticated` |
| `user_roles` | `user_id`, `role`, `approval_tier` (1 a 3; só para `aprovador`) |

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `approvals` `UPDATE` | `admin` e `aprovador` com alçada, só enquanto `decision = pending` (`approvals_update_aprovador`, `004`); `admin` e `comprador`, só de `approved` para `pending` (`025`) |
| `approvals` `INSERT` | `admin`, `comprador`, `cotador` (`033`) |
| `requisitions` `UPDATE` | `admin` e `aprovador` em `APROVAÇÃO`/`REJEITADO` (`002:242-252`) |
| `approval_items` | `SELECT`, `INSERT` e `UPDATE` a qualquer autenticado (`007`) |

🟡 O trigger `enforce_approvals_reopen_transition` (`025`) impede mudar valor, nível ou decisão de uma aprovação já decidida sem voltar a `pending`.

## Fluxo Principal

### A. Abrir a fila

1. `ApprovalPage` carrega os limites de alçada (`getTierThresholds`, falha silenciosa), a fila (`listPendingApprovalsClient`) e o escopo de gestor (`getManagerScopeClient`). (`approval.tsx:693-773`)
2. Enquanto o escopo do gestor não carrega, mostra um indicador; sem acesso, mostra "Acesso restrito". (`:1077-1091`)
3. Com `?req=`, abre a decisão da requisição correspondente; se não achar nas duas filas (alçada e gestor), avisa. (`:795-817`)

### B. Decisão do ticket inteiro

1. `openApproval` limpa justificativa, seleção e decisões por item; se há itens, pré-carrega as decisões já gravadas. (`:776-793`)
2. "Aprovar" → `approveRequisitionClient`; "Reprovar" exige justificativa na tela e chama `rejectRequisitionClient`. (`:819-903`)
3. Avisos: VP Click (`V3_approved`/`V3_rejected`) e WhatsApp (`COMPRA_APROVADA`, `REQUISITANTE_APROVADO_FINANCEIRO` ou `REQUISITANTE_REPROVADO_FINANCEIRO`). Recarrega a fila e invalida a rota.

### C. Decisão por item

1. As decisões vivem em `m2Decisions` (mapa por `approvalItemId`); a tela oferece decisão individual, em lote ("todos", "do filtro", "marcados") e filtro por fornecedor. (`:1029-1075`)
2. "Confirmar" abre um `AlertDialog` com contagem e valores; a gravação é `decideItemsClient` → RPC `decide_approval_items`. (`:905-1027`)
3. O RPC valida sessão, estado, alçada e cobertura, grava itens, `approvals`, `requisitions` e `audit_logs`, numa transação. (`031`)
4. Avisos conforme o resultado (aprovação total, parcial ou rejeição total; RN-18 do `requirements.md`).

```mermaid
flowchart TD
  A[Cotação concluída: requisição APROVAÇÃO, aprovação pending] --> B{Como decide?}
  B -->|Tela, sem itens| C[approveRequisitionClient / rejectRequisitionClient]
  B -->|Tela, com itens| D[decide_approval_items RPC atômica]
  B -->|Link do WhatsApp| E[quick_decide_approval service_role]
  C --> F{Resultado}
  D --> F
  E --> F
  F -->|aprovado total ou parcial| G[approval approved, requisição COMPRA]
  F -->|reprovado ou todos os itens reprovados| H[approval rejected, requisição REJEITADO]
```

### D. Link rápido

1. A notificação `APROVACAO_PENDENTE` calcula o nível pelo valor total, busca os aprovadores com `approval_tier` **igual** ao nível e seus números de WhatsApp. (`whatsapp/server.ts:318-322`)
2. Para cada destinatário, `createApprovalQuickLink(approvalId, userId)` emite um token; o texto leva "Aprovar/Reprovar direto pelo celular (vale 24h, uso único)" e o link `…/aprovar/<token>`, além do link do sistema; se a emissão falhar, vai só o link do sistema. (`:335-352`)
3. O requisitante recebe `REQUISITANTE_COTADO`. (`:360-366`)
4. A página `/aprovar/<token>` chama `getQuickApproval` (não consome o link) e mostra a prévia ou a mensagem de estado. (`aprovar.$token.tsx:46-48`)
5. "Aprovar" ou "Reprovar" (motivo obrigatório) chama `decideQuickApproval` → `quick_decide_approval`; a página dispara os avisos do fluxo logado. (`:55-100`)
6. A página oferece o link `/approval?req=<id>` para a decisão parcial. (`:225`)

## Fluxos Alternativos

- **Deep-link para quem não tem a aprovação:** o item some das duas filas e a tela avisa "provavelmente já foi decidido". 🟢
- **Decisão simultânea por item:** o RPC trava a linha e o segundo recebe "Esta aprovação já foi decidida por outra pessoa — atualize a página." 🟢
- **Decisão simultânea no ticket inteiro:** não há `FOR UPDATE` nem conferência de linhas afetadas; o desfecho depende da política (ver riscos). 🟡
- **Aprovação em lote com filtro:** só os itens visíveis (filtrados por fornecedor) mudam; a seleção é zerada depois de aplicar. 🟢
- **Reprovação com item aprovado na mesma confirmação:** a requisição vai a `COMPRA`; só os itens aprovados seguem à Compra. 🟢
- **Todos os itens reprovados:** aprovação `rejected` e requisição `REJEITADO`. 🟢
- **Link de aprovação já decidida no sistema:** a prévia diz "Esta aprovação já foi decidida." 🟢
- **Link com aprovador sem alçada atual:** a função recusa com "Você não tem alçada para aprovar o nível N." (a alçada é a de agora, não a da emissão). 🟢
- **Falha ao emitir o link:** a mensagem sai só com o link do sistema. 🟢
- **Custo Omie indisponível:** mostra o erro daquele produto e a decisão segue. 🟢
- **Limites de alçada indisponíveis:** os rótulos usam os padrões. 🟢

## Dependências

- **Supabase** (`supabaseBrowser`, `supabaseRest`): `approvals`, `approval_items`, `requisitions`, `requisition_items`, `quotations`, `quotation_suppliers`, `audit_logs`, `user_roles`, `settings`, `approval_quick_links`. 🟢
- **`getEnv`/`getSupabaseEnv`**: chave de serviço usada em `decideQuickApproval` (`fetch` direto ao RPC). 🟢
- **`features/admin/api::getTierThresholds`** e **`lib/approval`** (`approvalLevelLabels`, `DEFAULT_TIER_THRESHOLDS`). 🟢
- **`features/gestor/client`** (`getManagerScopeClient`, listas e ações de ciência), usado na mesma página. 🟢
- **`features/omie/client::getOmieProductCostClient`**: custo médio por código (M1). 🟢
- **`features/whatsapp`** (`notifyWhatsappClient`, `partialApprovalItemLabel`; no servidor, `APROVACAO_PENDENTE` e a emissão do link) e **`features/vpclick/client`** (`V3_approved`, `V3_rejected`). 🟢
- **`lib/m5-freight-summary::getM5SummaryItems`** e **`lib/excel-table`**. 🟢
- **`features/auth/auth-context`** (`useAuth`, `hasRole`) e **`components/access-guard`**. 🟢
- **UI:** `Card`, `Badge`, `Button`, `Input`, `Select`, `Dialog`, `AlertDialog`, `Textarea`, `Label`, `Checkbox`; `lucide-react`; `sonner`. 🟢
- **`features/comando/types::JsonValue`** (tipo de `module_data`). 🟢
- **Unidades vizinhas:** `cotacao` (cria a aprovação, reabre na correção), `compra` (consome `COMPRA` e os itens aprovados), `gestor-departamento`, `whatsapp-sla-links-rapidos`, `vpclick`, `movimentacoes` (lê `APPROVAL_*`). 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Alçada por faixa de valor, com `approval_tier` por aprovador e `admin` acima de tudo | `004`, `approval.ts` | 🟢 |
| Alçada imposta no banco (RLS e RPC), não só na tela | `004:25-37`, `031`, `036` | 🟢 |
| Aprovação **por item** com um RPC transacional, `SECURITY INVOKER` para manter a RLS | `031` (cabeçalho) | 🟢 |
| Decisão em lote para tickets de muitos itens (29 no maior até então) | `031` (cabeçalho), `item-decisions.ts` | 🟢 |
| Lógica de decisão por item em funções puras, testáveis | `item-decisions.ts` (cabeçalho) | 🟢 |
| Aprovação parcial segue para Compra; só reprovar tudo encerra | `031` | 🟢 |
| Link rápido: hash do token, uso único, amarrado a aprovação e aprovador, alçada revalidada | `036` (cabeçalho) | 🟢 |
| Link rápido decide o ticket inteiro; o parcial é pelo sistema | `036` (cabeçalho), `aprovar.$token.tsx:225` | 🟢 |
| Função do link rápido `SECURITY DEFINER` com `EXECUTE` só para `service_role` | `036` | 🟢 |
| Prazo do link ampliado de 4 para 24 horas (nenhum dos 37 links foi usado em 4 h) | `038` (cabeçalho) | 🟢 |
| O prazo vive no app (`QUICK_LINK_TTL_HOURS`), a mensagem de erro no SQL | `038`, `quick-link.server.ts` | 🟢 |
| Emissão do link no servidor, em arquivo separado (`node:crypto` fora do bundle do cliente) | `quick-link.server.ts` (cabeçalho) | 🟢 |
| Erros de negócio do SQL em português, repassados como estão à página | `quick-link.ts:130-155` | 🟢 |
| Decisão do ticket inteiro feita no navegador, sob RLS, sem RPC | `client.ts:140-228` | 🟢 (ADR-002) |
| Custo Omie buscado ao abrir o ticket, não em lote | `approval.tsx:714-755` | 🟢 |
| Notificações disparadas pelo cliente, inclusive na página pública | `approval.tsx:827-851`, `aprovar.$token.tsx:70-95` | 🟢 |
| Deep-link por `?req=` para as duas filas (alçada e gestor) | `approval.tsx:795-817` | 🟢 |
| Auditoria com ator por trigger (`set_audit_actor`) | `002:119-151` | 🟢 |

## Estado Interno

- **Página:** `approvals`, `approvalsLoaded`, `search`, `moduleFilter`, `levelFilter`, `selected`, `justification`, `isSaving`, `isGestor`, `deptsLoaded`, `thresholds`, `tierDeepLinkFound`, `gestorDeepLinkFound`, `deepLinkTierHandled` (ref). 🟢 (`:673-691`)
- **Por item:** `m2Decisions`, `selectedItemIds`, `supplierFilter`, `confirmItemsOpen` (o nome `m2Decisions` vem do uso original em M2). 🟢 (`:707-712`)
- **Omie:** `omieCosts` (por código: `loading`, `ok`, `error`). 🟢 (`:714-720`)
- **Derivados:** `decisionItems`, `hasItemDecisions`, `itemSummary`, `m2AllDecided`, `itemSuppliers`, `visibleItems`, `allVisibleSelected`, `rejectionReasonMissing`, `filteredApprovals`. 🟢 (`:1029-1043`, `:1095-1107`)
- **Link rápido (página):** `preview`, `loadError`, `notes`, `saving`, `error`, `done`. 🟢 (`aprovar.$token.tsx:36-43`)
- **Persistência:** nenhuma em `sessionStorage`; a única memória é o banco. As decisões por item não gravadas se perdem ao fechar o diálogo. 🟢
- **Efeitos:** carga dos limites (por `session`), carga da fila (por `session`), escopo do gestor (por `user`), custo Omie (por `selected`), deep-link (por fila e `?req`). 🟢

## Observabilidade

- Rastro em `audit_logs`: `APPROVAL_GRANTED` e `APPROVAL_REJECTED`; o caminho por item grava `decisions`, `approved_count`, `rejected_count` e `justification` em `details`; o link rápido grava `via: whatsapp_quick_link`; o do ticket inteiro grava só `{ justification }`. 🟢
- Ator: pelo trigger `set_audit_actor` (`auth.uid()` e nome do perfil) nos caminhos logados; explícito no link rápido (`actor_id` do dono do link). 🟢 No caminho do ticket inteiro, o `approver_id` vai também em `approvals`; **no link rápido, `approvals.approver_id` é o dono do link**. 🟢
- `approval_quick_links.used_at` e `used_decision` registram o uso do link; não há registro de aberturas, IP ou tentativas inválidas. 🟢
- Tabela `whatsapp_notification_log` (migração `028`) guarda as tentativas de envio, inclusive o aviso com o link. 🟡 (citada em `whatsapp/server.ts`; não lida)
- Falhas: `console.warn` nas notificações e na auditoria do caminho do ticket inteiro; `toast` com `error.message` nos erros. 🟢

## Riscos e Lacunas

- 🔴 **Ticket inteiro sem transação nem conferência de linhas:** `approveRequisitionClient` e `rejectRequisitionClient` fazem três escritas separadas. Uma queda após a primeira deixa `approvals.decision` já decidida e a requisição ainda em `APROVAÇÃO`; a fila (que lista só `pending`) a esconde. Um `UPDATE` bloqueado pela política afeta zero linhas **sem erro**: o código segue e muda a requisição. 🟢
- 🔴 **Corrida no ticket inteiro:** dois aprovadores abrem o mesmo ticket; o segundo, que já não passa pela política de `pending`, não grava a aprovação, mas grava `requisitions.status` e a auditoria de qualquer forma, e a mensagem de sucesso aparece. 🟡 (inferido das políticas; não executado)
- 🔴 **Link rápido sem login:** o token (256 bits, hash no banco, 24 h, uso único) é o único freio para decidir dinheiro. Sem limite de tentativas, sem IP, sem limite de valor, e a mensagem de WhatsApp pode ser encaminhada a quem não é o aprovador. 🟢
- 🔴 **Mensagem do link para o tier exato:** `approval_tier=eq.<nível>` exclui aprovadores de tier maior e o `admin` (RN-22); um nível sem aprovador de tier exato não recebe aviso, e só se registra `skipped_no_number` quando não há destinatário com número. 🟢
- 🔴 **Server functions de aprovação sem sessão:** `approveRequisition` e `rejectRequisition` (service role) não checam papel, alçada nem gravam `approver_id`; qualquer chamada direta aprova ou reprova qualquer aprovação. A rota importa só os tipos de `api.ts`. 🟢
- 🟡 **Total não recalculado:** `decide_approval_items` e `quick_decide_approval` não mudam `total_value`; a Compra e os relatórios que leem o total veem o valor da cotação, não o aprovado. 🟢
- 🟡 **Observação gravada em todos os itens:** o mesmo texto vai a `approval_items.notes` de cada item, inclusive dos aprovados; ao reabrir por correção de preço, `decided_at` zera mas `notes` fica. 🟡
- 🟡 **Link rápido em ticket com itens:** aprova ou reprova **todos** os itens sem mostrar a lista (a prévia só informa a contagem). 🟢
- 🟡 **Link de aprovador que perdeu a alçada:** a função recusa ao decidir, mas a prévia ainda mostra "ok" (só confere prazo, uso, decisão e status). 🟢 (`quick-link.ts:48-110`, `036`)
- 🟡 **Prévia e decisão separadas por consultas:** `getQuickApproval` faz 4 consultas e **não** trava nada; entre a prévia e o clique a aprovação pode mudar (a função trata). 🟢
- 🟡 **`listPendingApprovalsClient` filtra no navegador:** busca todas as aprovações pendentes e depois filtra por alçada; a RLS de leitura de `approvals` determina o que o aprovador realmente vê. 🟡 (política de `SELECT` não lida)
- 🟡 **Nível 1 mostra aprovador de nível 2:** a regra `approval_level <= maxApprovalTier` é a do banco; a tela de cartões conta pela fila já filtrada, então o aprovador de nível 1 vê "0" nos níveis 2 e 3, e não sabe que há pendências maiores. 🟡
- 🟡 **`m2Decisions` e `travelItems` para M1:** nomes herdados de M2; o código decide por item também em M1; risco só de leitura. 🟢
- 🟡 **Custo Omie:** uma chamada por código ao abrir; sem cache, sem limite, uma por produto do ticket (até dezenas). 🟡
- 🟡 **Rótulos do módulo duplicados:** `moduleLabel` do cliente repete a lista de módulos (M1 a M6) e devolve "M6 — Locação" para qualquer outro código. 🟢 (`client.ts:8-14`)
- 🟡 **Prazo dos links antigos:** links emitidos antes de `038` valem 4 h; a mensagem de erro diz 24 h. 🟢
- 🟡 **Papéis múltiplos:** o mesmo usuário pode cotar e aprovar o próprio ticket; nenhuma regra de segregação foi encontrada. 🟡
- 🟡 **Notificações disparadas por uma página pública:** a página `/aprovar/<token>` chama `notifyWhatsappClient` e `notifyVpClickClient`, funções de servidor sem sessão (ver `whatsapp-sla-links-rapidos` e `vpclick`). 🟢
- 🟡 **Aviso de `REQUISITANTE_COTADO` sem filtro de tentativa:** enviado a cada `APROVACAO_PENDENTE`, inclusive em reaprovações por correção de preço; o requisitante pode receber "foi cotada" mais de uma vez. 🟡 (`whatsapp/server.ts:360-366`, `cotacao` RN-45)
- 🔴 **Testes:** há testes só de `item-decisions` (11 casos) e do hash e do prazo do link; nada cobre `client.ts`, a rota, `decide_approval_items` nem `quick_decide_approval`. 🟢
- 🔴 **Cobertura:** não li `approval.tsx:1300-1770` por inteiro (li textos e botões), `aprovar.$token.tsx:100-264` por inteiro, as políticas de `SELECT` de `approvals`, nem `database/028`.
