# compra, Design Técnico

> Spec `design.md` da unit **V4 — Compra**: o COMO.
> Fontes lidas: `src/features/purchases/client.ts` (`:1-244`, por inteiro), `src/features/purchases/api.ts` (`:1-335`, por inteiro), `src/routes/purchasing.tsx` (`:1-771`, por inteiro), `database/001` (tabela `purchases`), `002` (políticas, `buyer_id`, `set_audit_actor`), `007` (`item_id`), e os trechos de `whatsapp/server.ts` e `vpclick/server.ts` citados no `requirements.md`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/purchasing` | `src/routes/purchasing.tsx` | `AccessGuard roles={["admin","comprador"]}` | Título "V4 Compra — VPRequisições"; sem `validateSearch` (não há deep-link por `?req=`) 🟢 (`:56-64`, `:289`) |

### Tipos principais 🟢 (`api.ts:51-92`)

| Tipo | Campos |
|------|--------|
| `PurchaseItem` | `requisitionId`, `approvalId`, `quotationId`, `purchaseId` (sempre `null` no cliente), `id` (ticket), `title`, `module` (rótulo), `moduleCode?`, `category` (`viagem`/`servico`/`frete`/`locacao`/`produto`/`manutencao`), `requesterName`, `requesterProfileId`, `requesterNotes`, `moduleData?`, `totalValue`, `approvalLevel` (1 a 3), `winCriteria`, `approvedBy`, `approvedAt`, `suppliers[]`, `status: "pendente"`, `approvedTravelItems?` |
| `PurchaseTravelItem` | `approvalItemId`, `itemId`, `itemType` (`voo`/`hotel`/`carro`/`produto`), `productCode?`, `quantity?`, `description?`, `supplierName`, `price` |
| `SupplierQuote` | `name`, `price`, `deadline`, `notes`, `isWinner` |

### Funções do cliente (`client.ts`, `supabaseBrowser`, sob RLS) 🟢

| Símbolo | Assinatura | Efeito |
|---------|-----------|--------|
| `listPendingPurchasesClient` | `() => Promise<PurchaseItem[]>` | Cascata de consultas (abaixo); devolve `[]` se não há aprovação `approved` |
| `confirmPurchaseClient` | `(input: { requisitionId, approvalId, supplierName, supplierPrice, purchaseOrderNumber, invoiceNumber?, paymentMethod?, notes?, requiresReceipt }) => Promise<void>` | `SELECT` da requisição → `upsert` em `purchases` → `UPDATE` em `requisitions` → `INSERT` em `audit_logs` |
| `getCategory(module)` | `string => categoria` | M1 `produto`, M2 `viagem`, M3 `servico`, M4 `manutencao`, M5 `frete`, resto `locacao` (`:5-20`) |
| `getModuleLabel(module)` | `string => rótulo` | "M1 — Produtos" a "M5 — Frete"; resto "M6 — Locação" (`:22-37`) |

Nenhuma é exportada além das duas primeiras; `getCategory` e `getModuleLabel` são privadas e **duplicadas** em `api.ts:106-138`. 🟢

### Server functions 🟢 (`api.ts`, `createServerFn`, service role via `supabaseRest`)

| Função | Método | Validação | Sessão | Uso |
|--------|--------|-----------|--------|-----|
| `listPendingPurchases` | GET | — | **Não** | **Sem chamador** (a rota importa só o tipo `PurchaseItem`) |
| `confirmPurchase` | POST | zod `confirmPurchaseSchema` | **Não** | **Sem chamador** |

`confirmPurchaseSchema`: `requisitionId` e `approvalId` UUID; `supplierName` com ao menos 1 caractere; `supplierPrice` não negativo; `purchaseOrderNumber` com `trim` e ao menos 1 caractere; `invoiceNumber`, `paymentMethod` e `notes` opcionais com `trim`; `requiresReceipt` booleano. 🟢 (`:94-104`)

Diferenças da versão do servidor frente à do cliente 🟢:

| Ponto | Cliente (`client.ts`) | Servidor (`api.ts`) |
|-------|----------------------|---------------------|
| Lista: `module_data` | Lê e devolve | **Não lê** (`moduleData` ausente) |
| Lista: itens aprovados (M1, M2) | Lê `approval_items` e `requisition_items` | **Não lê** (`approvedTravelItems` ausente) |
| Lista: `purchaseId` | `null` | Preenchido a partir de `purchases` |
| Lista: dependência de RLS | Sim | Não (ignora RLS) |
| Gravação | `upsert` via PostgREST sob a sessão | `POST` com `Prefer: resolution=merge-duplicates` e `on_conflict=requisition_id`, com service role |
| Falha na auditoria | `console.warn` | **Lança** (`logPurchaseEvent` não tem `try`) |
| Requisição inexistente | Lança o erro do `.single()` | Lança "Requisição não encontrada para compra." |

### Modelo de dados 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `purchases` | `id`, `requisition_id` (`UNIQUE`), `approval_id`, `supplier_name`, `supplier_price`, `purchase_order_number`, `invoice_number`, `payment_method`, `notes`, `requires_receipt`, `purchased_at`, `buyer_id` (padrão `auth.uid()`, `002:38-39`), `item_id` (`007`, sem preenchimento) |
| Lidas na fila | `approvals`, `requisitions`, `quotations`, `quotation_suppliers`, `approval_items`, `requisition_items` |
| Escritas | `purchases`, `requisitions` (`status`, `completed_at`), `audit_logs` |

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `purchases` `SELECT` | Quem enxerga a requisição (`purchases_select_authorized` por `can_view_requisition`, `002:323-327`) |
| `purchases` `INSERT`/`UPDATE` | `admin` e `comprador` (`purchases_manage_comprador`, `002:329-335`) |
| `requisitions` `UPDATE` | `admin` e `comprador` em `ABERTO`, `COTAÇÃO`, `COMPRA` e `RECEBIMENTO` (`002:230-240`) |

## Fluxo Principal

### A. Abrir a fila

1. `PurchasingPage` espera a sessão; com ela, chama `listPendingPurchasesClient()` e guarda o resultado em `items`. Não há `catch`: uma falha de carga deixa a lista vazia e vira rejeição não tratada. 🟢 (`purchasing.tsx:110-113`)
2. A lista passa por duas etapas de filtro no navegador: módulo (`moduleCode`) e busca (ticket, título, solicitante, sem diferenciar maiúsculas). 🟢 (`:275-286`)
3. Os três cartões de contagem usam a lista **sem filtro** (`pending`). 🟢 (`:303-326`)

### B. Montar a fila (`listPendingPurchasesClient`)

1. `approvals` com `decision = approved`, ordem crescente de `decided_at`. Se vazio, devolve `[]`. (`client.ts:40-46`)
2. `requisitions` com `id in (…)` e `status = COMPRA`. (`:48-56`)
3. `quotations` por `quotation_id` e `quotation_suppliers` por cotação (puladas se não há cotação). (`:58-75`)
4. Para M1 e M2: `approval_items` com `decision = approved` e, com os `item_id`, `requisition_items` (`product_code`, `description`, `quantity`). Estas duas consultas **ignoram o erro** (sem `error` lido). (`:89-134`)
5. Cada aprovação vira um `PurchaseItem`; sem requisição em `COMPRA`, é descartada. `approvedTravelItems` só é preenchido se houver ao menos um item aprovado. (`:136-179`)

```mermaid
flowchart TD
  A[approvals approved] --> B[requisitions em COMPRA]
  B --> C[quotations + quotation_suppliers]
  B --> D{módulo M1 ou M2?}
  D -->|sim| E[approval_items approved + requisition_items]
  D -->|não| F[sem itens]
  C --> G[PurchaseItem]
  E --> G
  F --> G
```

### C. Registrar a compra (`handleFinalize`)

1. Define `approvedItems` e `hasApprovedItems`. Sem itens aprovados, busca o fornecedor com `isWinner`; sem vencedor, mostra o banner e para. (`:181-197`)
2. Exige número do pedido (`trim`) e, se V5 está marcado, o motivo. Cada falha mostra mensagem e ação no banner, sem chamar o servidor. (`:199-214`)
3. Consolida fornecedor (nomes distintos unidos por vírgula, ou o do vencedor) e valor (soma dos itens, ou o do vencedor). (`:216-222`)
4. `confirmPurchaseClient` com `requiresReceipt = sendToV5`; as observações levam `Motivo V5: …` ao final quando há V5. (`:224-239`)
5. Em sucesso: `toast`, `notifyVpClickClient` (`V4`) e `notifyWhatsappClient` (`REQUISITANTE_COMPRADO`) sem esperar; fecha o diálogo, recarrega a fila e chama `router.invalidate()`. (`:241-266`)
6. Em erro: `extractError` traduz o erro em `{ message, action }` e o diálogo permanece aberto. (`:267-271`)

### D. Gravação (`confirmPurchaseClient`)

1. `SELECT ticket_number, status` da requisição (`.single()`). (`client.ts:193-198`)
2. `upsert` em `purchases` por `requisition_id`; `purchased_at = agora`; `invoice_number`, `payment_method` e `notes` viram `null` quando vazios. (`:200-215`)
3. `UPDATE requisitions` para `RECEBIMENTO` (`completed_at = null`) ou `CONCLUÍDO` (`completed_at = agora`). (`:217-225`)
4. `INSERT audit_logs` `PURCHASE_CONFIRMED` com `old_status` (lido no passo 1) e `new_status`; `details` leva fornecedor, valor, pedido, NF, pagamento, observações e `requires_receipt`. Falha só gera `console.warn`. (`:227-243`)

```mermaid
sequenceDiagram
  participant U as Comprador
  participant P as purchasing.tsx
  participant C as client.ts
  participant DB as Supabase (RLS)
  U->>P: Finalizar Compra
  P->>P: valida vencedor, pedido, motivo V5
  P->>C: confirmPurchaseClient
  C->>DB: SELECT requisitions (ticket, status)
  C->>DB: UPSERT purchases (onConflict requisition_id)
  C->>DB: UPDATE requisitions (RECEBIMENTO ou CONCLUÍDO)
  C->>DB: INSERT audit_logs PURCHASE_CONFIRMED
  P-->>U: toast + recarrega fila
  P--)P: notifyVpClick V4 e WhatsApp (sem esperar)
```

## Fluxos Alternativos

- **Sem vencedor definido (modo vencedor):** a compra é recusada no cliente, com orientação de voltar à V2. 🟢 (`purchasing.tsx:190-197`)
- **Número do pedido em branco ou só espaços:** recusado no cliente. O valor enviado a `confirmPurchaseClient` é o **texto sem `trim`** (`purchaseOrderNumber` cru, `:231`), então um pedido com espaços nas pontas é gravado como digitado. 🟢
- **V5 sem motivo:** recusado no cliente. 🟢
- **V5 marcado:** requisição vai a `RECEBIMENTO`, sem `completed_at`; o VP Click cria a tarefa "Receber". 🟢
- **V5 desmarcado:** requisição vai a `CONCLUÍDO`, com `completed_at = agora`. 🟢
- **Falha de permissão (`42501`, "permission", "policy"):** banner "Sem permissão para registrar esta compra." 🟢
- **Falha na segunda escrita (`requisitions`):** a compra já está gravada e a requisição segue em `COMPRA`; a compra reaparece na fila e a repetição sobrescreve. 🟢
- **`UPDATE` bloqueado por RLS:** zero linhas afetadas, sem erro; a tela mostra sucesso e a requisição segue em `COMPRA`. 🟡
- **Falha da auditoria:** só `console.warn`; a compra e a mudança de estado permanecem. 🟢
- **Falha de notificação:** `console.warn`; não afeta a compra. 🟢
- **Falha ao recarregar a fila depois da gravação:** a compra já foi feita, mas o erro cai no `catch` e o banner mostra o erro da recarga como se fosse da compra. 🟡 (`purchasing.tsx:265-269`, a recarga está dentro do `try`)
- **Fila vazia:** mostra "Nenhuma compra aprovada pendente."; busca e filtro somem. 🟢
- **Filtro sem resultado:** "Nenhum resultado para os filtros atuais." 🟢
- **Fechar o diálogo:** zera todos os campos; reabrir o mesmo ticket começa em branco. 🟢 (`:126-135`)
- **Usuário sem papel:** `AccessGuard` mostra "Acesso restrito". 🟢

## Dependências

- **Supabase** (`supabaseBrowser`; no servidor, `supabaseRest`): tabelas listadas no modelo de dados. 🟢
- **`features/auth/auth-context::useAuth`** (só `session`) e **`components/access-guard`**. 🟢
- **`features/vpclick/client::notifyVpClickClient`** (estágio `V4`, com `requiresReceipt`). 🟢
- **`features/whatsapp/client::notifyWhatsappClient`** (estágio `REQUISITANTE_COMPRADO`). 🟢
- **`lib/m5-freight-summary::getM5SummaryItems`**: resumo de M5 no diálogo. 🟢
- **`features/comando/types::JsonValue`**: tipo de `module_data`. 🟢
- **`@tanstack/react-router`** (`createFileRoute`, `useRouter`, `Link` para `/movimentacoes?ticket=`), **`sonner`**, **`lucide-react`**, componentes de UI (`Card`, `Badge`, `Button`, `Select`, `Dialog`, `Checkbox`, `Label`, `Textarea`, `Input`). 🟢
- **Unidades vizinhas:** `aprovacao` (produz `approvals` e `approval_items`, e leva a `COMPRA`), `cotacao` (fornecedores e vencedor; reabre a compra na correção de preço), `recebimento` (consome `RECEBIMENTO`; pode devolver à `COMPRA`), `movimentacoes` (lê `PURCHASE_CONFIRMED`), `whatsapp-sla-links-rapidos`, `vpclick`. 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Gravação no navegador, sob RLS, sem RPC (ADR-002) | `client.ts:182-244` | 🟢 |
| Duas implementações paralelas da mesma lógica (cliente e servidor), só a do cliente em uso | `client.ts`, `api.ts:205-334`, `purchasing.tsx:47,50` | 🟢 |
| Registro único por requisição, gravado por `upsert` (idempotente por design, mas sobrescreve) | `001:139`, `client.ts:200-215` | 🟢 |
| Fornecedor e valor vêm do aprovado e não são editáveis | `purchasing.tsx:216-222`, `:485` | 🟢 |
| Compra fracionada consolidada em um só registro (nomes unidos, valores somados) | `purchasing.tsx:217-222` | 🟢 |
| Destino definido pelo comprador: V5 opcional, padrão por categoria | `purchasing.tsx:66-74`, `:101`, `:117` | 🟢 |
| Motivo de V5 guardado dentro das observações, em texto | `purchasing.tsx:234-237` | 🟢 |
| `buyer_id` preenchido por padrão da coluna, não enviado | `client.ts:200-212`, `002:38-39` | 🟢 |
| Validação de negócio só na tela (vencedor, pedido, motivo V5); o banco não valida nada disso | `purchasing.tsx:186-214`, `001` | 🟢 |
| Erros traduzidos para `{ mensagem, ação }` | `purchasing.tsx:137-175` | 🟢 |
| Notificações disparadas pelo cliente, sem esperar | `purchasing.tsx:246-263` | 🟢 |
| Filtros e contagens calculados no navegador sobre a lista completa | `purchasing.tsx:274-286` | 🟢 |
| Fila reconsultada por inteiro depois de cada compra | `purchasing.tsx:265` | 🟢 |
| Auditoria com ator por trigger (`set_audit_actor`) | `002:119-151` | 🟢 |

## Estado Interno

- **Página:** `items`, `search`, `moduleFilter` (padrão `"Todos"`), `selected`, `sendToV5`, `v5Reason`, `purchaseOrderNumber`, `invoiceNumber`, `paymentMethod`, `notes`, `isSaving`, `dialogError`. 🟢 (`:97-108`)
- **Derivados:** `pending` (= `items`), `filteredPending`. 🟢 (`:274-286`)
- **Reinício:** `openDetail` e `closeDialog` zeram os campos; `openDetail` define `sendToV5` pelo padrão da categoria. 🟢 (`:115-135`)
- **Efeitos:** uma carga, dependente de `session`. 🟢 (`:110-113`)
- **Persistência:** nenhuma em `sessionStorage`; o rascunho de uma compra se perde ao fechar o diálogo ou a aba. 🟢
- **Estado no banco:** `purchases` (uma linha por requisição) e `requisitions.status` (`COMPRA` → `RECEBIMENTO` ou `CONCLUÍDO`). 🟢

## Observabilidade

- Rastro em `audit_logs`: `PURCHASE_CONFIRMED` com `old_status`, `new_status` e `details` (fornecedor, valor, pedido, NF, pagamento, observações, `requires_receipt`). 🟢
- Ator: trigger `set_audit_actor` (`auth.uid()` e nome do perfil); `purchases.buyer_id` guarda o comprador. 🟢
- Datas: `purchases.purchased_at` (agora, a cada regravação) e `requisitions.completed_at` (só em `CONCLUÍDO`). 🟢
- Falhas: `console.warn("[audit_logs] failed:")`, `console.warn` nas notificações; `toast` de sucesso e banner de erro no diálogo. 🟢
- Sem métrica, sem trace; a carga inicial não tem tratamento de erro visível. 🟢
- A auditoria de uma recompra não distingue a primeira compra da repetição: ambas gravam `PURCHASE_CONFIRMED`; só o histórico de `audit_logs` preserva o que foi sobrescrito em `purchases`. 🟡

## Riscos e Lacunas

- 🔴 **Três escritas sem transação nem conferência de linhas** (`client.ts:200-243`): falha entre `purchases` e `requisitions` deixa a compra gravada com a requisição em `COMPRA`; um `UPDATE` bloqueado pela política afeta zero linhas sem erro e a tela mostra sucesso. 🟢 / 🟡
- 🔴 **Recompra sobrescreve sem histórico em `purchases`:** o diálogo abre vazio e o `upsert` troca pedido, nota e pagamento; só `audit_logs` guarda o anterior. A correção de preço diz que "PO e nota já preenchidos permanecem" (`cotacao`), mas a tela não os mostra nem os preserva. 🟡
- 🔴 **Server functions de compra sem sessão** (`api.ts:205-334`): `confirmPurchase` e `listPendingPurchases` usam service role sem checar papel; qualquer chamada direta grava compra e conclui a requisição. A rota não as chama, mas elas estão expostas. 🟢
- 🔴 **Validação só na tela:** nenhuma regra (pedido obrigatório, vencedor, motivo V5, `requiresReceipt` coerente com a categoria) existe no banco; o `check` de `status` e a coerência de `completed_at` não são impostos por constraint. 🟡 (`001` lido só na tabela `purchases`)
- 🟡 **`purchaseOrderNumber` enviado sem `trim`:** o cliente valida com `trim()` mas grava o texto cru; o servidor aplicaria `trim` (zod). Comportamentos diferentes para a mesma entrada. 🟢 (`purchasing.tsx:199`, `:231`; `api.ts:99`)
- 🟡 **Erro de recarga mostrado como erro de compra:** `setItems(await listPendingPurchasesClient())` e `router.invalidate()` estão dentro do `try`. 🟡
- 🟡 **Consultas de itens aprovados sem leitura de erro:** falha em `approval_items` ou `requisition_items` esconde os itens e a compra cai, sem aviso, no modo do vencedor; para M1/M2 com cotação sem vencedor, vira o erro "Nenhum fornecedor vencedor definido". 🟡 (`client.ts:99-116`)
- 🟡 **Duplicação de `getCategory` e `getModuleLabel`** entre `client.ts` e `api.ts`, e **qualquer módulo diferente de M1 a M5 vira "M6 — Locação"** (inclui M7, se um dia aparecer na fila). 🟢
- 🟡 **Fila sem paginação e em cascata:** 4 a 6 consultas por carga, todas as aprovações `approved` de todos os tempos (o filtro por `COMPRA` só vem na segunda consulta), o que cresce com o histórico. 🟢 (`client.ts:40-62`)
- 🟡 **`in (…)` com muitos IDs:** a lista de `requisition_id` vai na URL do PostgREST; um histórico grande de aprovações `approved` pode estourar o tamanho da URL. 🟡 (`client.ts:48-54`)
- 🟡 **`approvedBy` fixo "Aprovador"** e `purchaseId` fixo `null` no caminho do cliente. 🟢 (`client.ts:148`, `:161`)
- 🟡 **Cartão "Tendem a ir para V5" conta por categoria,** não pelo que o comprador marcará. 🟢
- 🔴 **Testes:** não há teste de `client.ts`, `api.ts` nem de `/purchasing`. 🟢
- 🔴 **Cobertura:** a tela de Recebimento (`receipt.tsx`) e o trato de `requires_receipt` e da devolução à `COMPRA` não foram lidos nesta unit; a política de `SELECT` de `approvals` e o corpo do trigger de auditoria foram lidos por citação (`002`), não por reexecução.
