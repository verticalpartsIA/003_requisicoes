# recebimento, Design Técnico

> Spec `design.md` da unit **V5 — Recebimento**: o COMO.
> Fontes lidas: `src/routes/receipt.tsx` (`:1-555`, por inteiro), `src/features/receipts/client.ts` (`:1-159`, por inteiro), `src/features/receipts/api.ts` (`:1-224`, por inteiro), `database/001` (tabela `receipts`, tipo `receipt_condition`, trigger `updated_at`), `002` (`:225-264`, `:336-347`), `007` (`:34-59`), `024`, e os trechos de `whatsapp/server.ts` (`:412-437`) e `vpclick/server.ts` (`:355-381`).
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/receipt` | `src/routes/receipt.tsx` | `AccessGuard roles={["admin","almoxarife"]}` | Título "V5 Recebimento — VPRequisições"; sem `validateSearch` (não há deep-link por `?req=`, apesar de o VP Click apontar para `/receipt`) 🟢 (`:51-62`, `:235`; `vpclick/server.ts:369`) |

### Tipos principais 🟢 (`api.ts:31-57`)

| Tipo | Campos |
|------|--------|
| `PendingReceiptItem` | `receiptId` (`null` no cliente), `requisitionId`, `purchaseId`, `id` (ticket), `requisition` (o mesmo ticket), `description` (título), `supplier`, `requester`, `category` (texto com acento), `moduleCode`, `purchaseDate` (já formatada, ou "—"), `purchaseOrderNumber`, `invoiceNumber`, `items?` |
| `ReceiptLineItem` | `id`, `productCode`, `description`, `quantity`, `receivedAt` |
| `Condition` (local à tela) | `"ok"` \| `"damaged"` \| `"mismatch"` \| `""` (`receipt.tsx:64`) |

### Funções do cliente (`client.ts`, `supabaseBrowser`, sob RLS) 🟢

| Símbolo | Assinatura | Efeito |
|---------|-----------|--------|
| `listPendingReceiptsClient` | `() => Promise<PendingReceiptItem[]>` | Requisições em `RECEBIMENTO` → compras → (M1) itens de produto; devolve `[]` se não há requisição |
| `markReceiptItemClient` | `(itemId: string, received: boolean) => Promise<void>` | Lê o usuário (`auth.getUser`) e faz `UPDATE requisition_items` (`received_at`, `received_by`) |
| `registerReceiptClient` | `(input: { requisitionId, purchaseId, delivererName?, carrierCompany?, condition, notes? }) => Promise<{ condition, redirectedToPurchase }>` | Valida o motivo → `SELECT` da requisição → `upsert` em `receipts` → `UPDATE` da requisição → `INSERT` em `audit_logs` |
| `getCategory(module)` | `string => texto` | "produto", "viagem", "serviço", "manutenção", "frete", resto "locação" (`:4-13`) |

`getCategory` é privada e **duplicada** em `api.ts:68-83`; em V5 devolve texto com acento e, ao contrário de V4, **não existe** `getModuleLabel`: o módulo nas notificações é a própria categoria. 🟢

### Server functions 🟢 (`api.ts`, `createServerFn`, service role via `supabaseRest`)

| Função | Método | Validação | Sessão | Uso |
|--------|--------|-----------|--------|-----|
| `listPendingReceipts` | GET | — | **Não** | **Sem chamador** |
| `registerReceipt` | POST | zod `registerReceiptSchema` | **Não** | **Sem chamador** |

`registerReceiptSchema`: `requisitionId` e `purchaseId` UUID; `delivererName`, `carrierCompany` e `notes` opcionais com `trim`; `condition` enumerado. 🟢 (`:59-66`)

Diferenças da versão do servidor frente à do cliente 🟢:

| Ponto | Cliente (`client.ts`) | Servidor (`api.ts`) |
|-------|----------------------|---------------------|
| Lista: itens de M1 | Lê `requisition_items` (`items` com 2+) | **Não lê** (`items` ausente; sem recebimento parcial) |
| Lista: `receiptId` | `null` | Preenchido a partir de `receipts` |
| Lista: dependência de RLS | Sim | Não |
| Gravação do recibo | `upsert` sob a sessão | `POST` com `Prefer: resolution=merge-duplicates` e `on_conflict=requisition_id`, service role |
| Falha na auditoria | `console.warn` | **Lança** (`logReceiptEvent` não tem `try`) |
| Requisição inexistente | Erro do `.single()` | "Requisição não encontrada para recebimento." |
| Retorno | `{ condition, redirectedToPurchase }` | `{ success: true, condition, redirectedToPurchase }` |
| `trim` do motivo | Só na checagem (`input.notes?.trim()`); grava `notes` cru | zod aplica `trim` e grava o texto aparado |

### Modelo de dados 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `receipts` | `id`, `requisition_id` (`UNIQUE`, `ON DELETE CASCADE`), `purchase_id` (`ON DELETE SET NULL`), `deliverer_name`, `carrier_company`, `condition` (`receipt_condition`: `ok`, `damaged`, `mismatch`; `NOT NULL`), `notes`, `received_by` (padrão `auth.uid()`, `002:41-42`; não enviado pelo cliente), `received_at` (padrão `now()`), `created_at`, `updated_at` (trigger `set_updated_at`) |
| `requisition_items` | `received_at timestamptz`, `received_by uuid` (`024`); lidos: `product_code`, `description`, `quantity`, `sort_order`, `item_type` |
| Lidas na fila | `requisitions`, `purchases` |
| Escritas | `receipts`, `requisitions` (`status`, `completed_at`), `audit_logs`, `requisition_items` (marcação por item) |

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `receipts` `SELECT` | Quem enxerga a requisição (`receipts_select_authorized`, `002:336-340`) |
| `receipts` `INSERT`/`UPDATE`/`DELETE` | `admin` e `almoxarife` (`receipts_manage_almoxarife`, `for all`, `002:342-347`) |
| `requisitions` `UPDATE` | `almoxarife` e `admin`, só em `RECEBIMENTO` (`002:254-264`); `admin` e `comprador` em `ABERTO`, `COTAÇÃO`, `COMPRA` e `RECEBIMENTO` (`002:230-240`) |
| `requisition_items` `SELECT`/`INSERT`/`UPDATE` | Qualquer autenticado (`007:38-45`); `DELETE` por política própria (`023:37-40`) |

🟡 A `001` ainda cria `receipts_authenticated_all` (todos os autenticados, `for all`, `001:353-359`); a `002` a derruba (`002:161`). Vale o estado final da `002`.

## Fluxo Principal

### A. Abrir a fila

1. `ReceiptPage` espera a sessão; com ela, chama `listPendingReceiptsClient()` e guarda em `pendingItems`. Não há `catch`: falha de carga deixa a lista vazia e vira rejeição não tratada. 🟢 (`:82-85`)
2. Filtros no navegador: módulo (`moduleCode`) e busca (ticket, título, solicitante, sem diferenciar maiúsculas). 🟢 (`:221-232`)
3. O cartão "Aguardando Recebimento" usa `pendingItems.length`, sem filtro. 🟢 (`:256`)

### B. Montar a fila (`listPendingReceiptsClient`)

1. `requisitions` com `status = RECEBIMENTO`, ordem crescente de `updated_at`; vazio devolve `[]`. (`client.ts:16-22`)
2. `purchases` por `requisition_id in (…)`. (`:24-31`)
3. Só para M1: `requisition_items` com `item_type = produto`, ordem de `sort_order`, com `received_at`. (`:35-56`)
4. Cada requisição vira um `PendingReceiptItem`; sem compra, é descartada. `items` só vai preenchido se houver **mais de um** produto. (`:58-82`)

```mermaid
flowchart TD
  A[requisitions em RECEBIMENTO] --> B[purchases por requisição]
  A --> C{módulo M1?}
  C -->|sim| D[requisition_items produto, ordenados]
  C -->|não| E[sem itens]
  B --> F[PendingReceiptItem]
  D --> G{mais de 1 item?}
  G -->|sim| F
  G -->|não| F
  E --> F
```

### C. Marcar um item (M1 com 2+ itens)

1. `toggleItemReceived` calcula `willReceive = !item.receivedAt`, trava o checkbox do item e atualiza `dialogItems` na hora. (`receipt.tsx:109-119`)
2. `markReceiptItemClient` lê o usuário e faz o `UPDATE`. (`client.ts:88-98`)
3. Em sucesso, replica a marcação em `pendingItems` (o contador da fila reflete). Em erro, restaura o item e mostra `toast.error`. (`receipt.tsx:120-143`)

🟡 A data da marcação mostrada na tela é `new Date()` do navegador, e a gravada é outro `new Date()` do cliente; podem diferir em milissegundos.

### D. Registrar o recebimento (`handleSubmit`)

1. Exige conformidade; exige motivo quando `damaged` ou `mismatch`; para M1 com itens, exige todos marcados. Cada falha é um `toast.error` e nada é enviado. (`receipt.tsx:145-164`)
2. `registerReceiptClient` com `purchaseId`, entregador, empresa, conformidade e observações. (`:169-176`)
3. Em sucesso: `notifyVpClickClient` (`V5`) e `notifyWhatsappClient` (`EXPEDICAO_RECEBIMENTO`) sem esperar; fecha o diálogo, recarrega a fila, invalida a rota e mostra os `toast`s de resultado. (`:178-204`)
4. Em erro: `toast.error` e o diálogo permanece aberto. (`:205-211`)

### E. Gravação (`registerReceiptClient`)

1. Repete a regra do motivo obrigatório. (`client.ts:108-110`)
2. `SELECT ticket_number, status` da requisição (`.single()`). (`:112-117`)
3. `upsert` em `receipts` com `received_at = agora`; entregador, empresa e observações vazios viram `null`. (`:119-128`)
4. `UPDATE requisitions`: `ok` leva a `CONCLUÍDO` com `completed_at = agora`; os demais a `COMPRA` com `completed_at = null`. (`:130-138`)
5. `INSERT audit_logs` `RECEIPT_REGISTERED`, com `old_status` lido no passo 2. Falha só gera `console.warn`. (`:140-153`)
6. Retorna `{ condition, redirectedToPurchase }`. (`:155-158`)

```mermaid
sequenceDiagram
  participant U as Almoxarife
  participant P as receipt.tsx
  participant C as client.ts
  participant DB as Supabase (RLS)
  U->>P: marca itens (M1)
  P->>C: markReceiptItemClient (um UPDATE por item)
  U->>P: Finalizar Recebimento
  P->>P: valida conformidade, motivo, itens
  P->>C: registerReceiptClient
  C->>DB: SELECT requisitions (ticket, status)
  C->>DB: UPSERT receipts
  C->>DB: UPDATE requisitions (CONCLUÍDO ou COMPRA)
  C->>DB: INSERT audit_logs RECEIPT_REGISTERED
  P-->>U: toast + recarrega fila
  P--)P: notifyVpClick V5 e WhatsApp EXPEDICAO_RECEBIMENTO (sem esperar)
```

### F. Notificações (servidor)

1. `V5`: busca a tarefa `V4` da requisição e a marca como concluída; sem tarefa, nada. (`vpclick/server.ts:377-381`)
2. `EXPEDICAO_RECEBIMENTO`: usuários com papel `expedicao` → números de WhatsApp → mensagem "Chegou material…" com fornecedor e solicitante; depois, o requisitante (resolvido por `requesterId` ou pela requisição) recebe a segunda mensagem, **só se** o número dele não estava entre os da expedição; o registro de envio dessa segunda leva `stage = REQUISITANTE_RECEBIDO`. (`whatsapp/server.ts:416-437`)

## Fluxos Alternativos

- **Sem conformidade escolhida:** `toast.error("Selecione a conformidade do produto.")`. 🟢
- **Divergência sem motivo:** `toast.error` na tela; o cliente repete a regra com outra frase. A tela barra antes, então a frase do cliente só aparece por chamada direta. 🟢
- **Item pendente (M1):** `toast.error` com a contagem e singular ou plural; vale também para `damaged` e `mismatch`. 🟢
- **Item único em M1 ou módulo diferente de M1:** sem lista de itens; a finalização é só pela conformidade. 🟢
- **Falha ao marcar item:** reversão e `toast.error`; o item volta ao estado anterior. 🟢
- **Falha na segunda escrita (`requisitions`):** o recibo já está gravado e a requisição segue em `RECEBIMENTO`; o recibo reaparece na repetição, que o sobrescreve. 🟢
- **`UPDATE` bloqueado por RLS:** zero linhas afetadas, sem erro; a tela mostra sucesso e a requisição segue em `RECEBIMENTO`. 🟡
- **Falha da auditoria:** só `console.warn`. 🟢
- **Falha de notificação:** `console.warn`; não afeta o recebimento. 🟢
- **Falha ao recarregar a fila depois da gravação:** cai no `catch` e mostra `toast.error` como se o recebimento tivesse falhado, embora tenha sido gravado, e os `toast`s de sucesso não aparecem. 🟡 (`receipt.tsx:195-211`, a recarga está dentro do `try`)
- **Não conforme (`damaged` ou `mismatch`):** a requisição volta a `COMPRA` sem `completed_at`; a Compra a lista de novo (e sobrescreve a compra ao regravar); o aviso de chegada sai assim mesmo. 🟢
- **Entregador e empresa em branco:** gravados como `null`. 🟢
- **Fechar o diálogo:** zera campos e itens do diálogo; **as marcações por item ficam gravadas** no banco. 🟢 (`:99-107`)
- **Reabrir o mesmo ticket:** os itens vêm de `item.items` (a fila em memória, atualizada pelas marcações). 🟢 (`:95`)
- **Fila vazia / filtro sem resultado:** "Nenhum recebimento pendente." e "Nenhum resultado para os filtros atuais." 🟢
- **Usuário sem papel:** `AccessGuard` mostra "Acesso restrito". 🟢

## Dependências

- **Supabase** (`supabaseBrowser`; no servidor, `supabaseRest`): tabelas do modelo de dados. 🟢
- **`features/auth/auth-context::useAuth`** (só `session`) e **`components/access-guard`**. 🟢
- **`features/vpclick/client::notifyVpClickClient`** (estágio `V5`). 🟢
- **`features/whatsapp/client::notifyWhatsappClient`** (estágio `EXPEDICAO_RECEBIMENTO`, com `supplierName`). 🟢
- **`lib/excel-table`**: estilos da tabela de itens; **`lib/utils::cn`**. 🟢
- **`@tanstack/react-router`** (`createFileRoute`, `useRouter`, `Link` para `/movimentacoes?ticket=`), **`sonner`**, **`lucide-react`**, componentes de UI (`Card`, `Button`, `Input`, `Select`, `Textarea`, `Badge`, `Dialog`). 🟢
- **Papéis:** `almoxarife` (acesso), `expedicao` (destinatário do WhatsApp). 🟢
- **Unidades vizinhas:** `compra` (cria `purchases` e leva a `RECEBIMENTO`; recebe de volta em `COMPRA`), `requisicoes-m1-produtos` (cria `requisition_items`), `cotacao` (item a item em M1, migração `023`), `movimentacoes` (lê `RECEIPT_REGISTERED`), `whatsapp-sla-links-rapidos`, `vpclick`. 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Gravação no navegador, sob RLS, sem RPC (ADR-002) | `client.ts:100-159` | 🟢 |
| Duas implementações paralelas da mesma lógica (cliente e servidor), só a do cliente em uso, e já divergentes | `client.ts`, `api.ts:108-224`, `receipt.tsx:37-44` | 🟢 |
| Recibo único por requisição, gravado por `upsert` (sobrescreve) | `001:156`, `client.ts:119-127` | 🟢 |
| Resultado binário: `ok` conclui, qualquer outro devolve à Compra | `client.ts:130-138` | 🟢 |
| Recebimento por item sem tabela nova: duas colunas em `requisition_items` | `024` (cabeçalho) | 🟢 |
| Marcação por item gravada na hora, não na finalização, com UI otimista e reversão | `receipt.tsx:109-143`, `client.ts:88-98` | 🟢 |
| Lista de itens só para M1 com mais de um produto | `client.ts:35`, `:79` | 🟢 |
| Todos os itens marcados para finalizar, mesmo em não conformidade | `receipt.tsx:156-164` | 🟢 |
| Motivo obrigatório em divergência validado na tela e no cliente; o banco não valida | `receipt.tsx:150`, `client.ts:108`, `001:154-166` | 🟢 |
| Notificações disparadas pelo cliente, sem esperar, sem variar com a conformidade | `receipt.tsx:178-194` | 🟢 |
| Aviso de chegada a um papel (`expedicao`) e, separado, ao requisitante, com deduplicação por número | `whatsapp/server.ts:416-437` | 🟢 |
| Filtros e contagem calculados no navegador sobre a lista completa | `receipt.tsx:221-232` | 🟢 |
| Fila reconsultada por inteiro depois de cada recebimento | `receipt.tsx:196` | 🟢 |
| Auditoria com ator por trigger (`set_audit_actor`) | `002:119-151` | 🟢 |

## Estado Interno

- **Página:** `pendingItems`, `search`, `moduleFilter` (padrão `"Todos"`), `selectedItem`, `dialogOpen`, `delivererName`, `carrierCompany`, `condition` (padrão `""`), `notes`, `isSaving`, `dialogItems`, `togglingItemId`. 🟢 (`:69-80`)
- **Derivados:** `needsNotes` (`damaged` ou `mismatch`), `filteredItems`. 🟢 (`:87`, `:221-232`)
- **Reinício:** `openReceiptForm` e `closeDialog` zeram os campos; `openReceiptForm` copia `item.items` para `dialogItems`. 🟢 (`:89-107`)
- **Efeitos:** uma carga, dependente de `session`. 🟢 (`:82-85`)
- **Divergência de estado:** `dialogItems` é cópia local; a marcação atualiza `dialogItems` e `pendingItems` separadamente. Se o `pendingItems` for recarregado com o diálogo aberto, não há sincronização (a recarga só ocorre após finalizar). 🟡
- **Persistência:** nenhuma em `sessionStorage`; a única memória é o banco. O que o almoxarife digitou (entregador, conformidade, motivo) se perde ao fechar o diálogo, mas as marcações por item permanecem. 🟢
- **Estado no banco:** `receipts` (uma linha por requisição), `requisitions.status` (`RECEBIMENTO` → `CONCLUÍDO` ou `COMPRA`), `requisition_items.received_at/received_by`. 🟢

## Observabilidade

- Rastro em `audit_logs`: `RECEIPT_REGISTERED` com `old_status`, `new_status` e `details` (conformidade, entregador, empresa, observações). **Não registra** quais itens estavam marcados nem a hora de cada marcação; a marcação por item **não gera auditoria**, só `received_at` e `received_by` em `requisition_items`. 🟢
- Ator: trigger `set_audit_actor` (`auth.uid()` e nome do perfil) em `audit_logs`; `receipts.received_by` vem do padrão da coluna (`auth.uid()`); em regravação por `upsert` o valor da primeira passagem tende a permanecer. 🟡
- Datas: `receipts.received_at` (agora, a cada regravação), `requisitions.completed_at` (só em `CONCLUÍDO`), `receipts.updated_at` (trigger). 🟢
- Notificações: tentativas de WhatsApp em `whatsapp_notification_log` (citada em `whatsapp/server.ts`, não lida nesta unit), com `stage = REQUISITANTE_RECEBIDO` para o aviso ao requisitante. 🟡
- Falhas: `console.warn("[audit_logs] failed:")`, `console.warn` nas notificações; `toast` de sucesso e de erro. Sem métrica nem trace. 🟢
- A auditoria de um segundo recebimento não distingue a primeira passagem da repetição: ambas gravam `RECEIPT_REGISTERED`. 🟡

## Riscos e Lacunas

- 🔴 **Três escritas sem transação nem conferência de linhas** (`client.ts:119-153`): falha entre `receipts` e `requisitions` deixa o recibo gravado com a requisição em `RECEBIMENTO`; um `UPDATE` bloqueado pela política afeta zero linhas sem erro e a tela mostra sucesso. 🟢 / 🟡
- 🔴 **Server functions de recebimento sem sessão** (`api.ts:108-224`): `registerReceipt` e `listPendingReceipts` usam service role sem checar papel; qualquer chamada direta conclui uma requisição ou a devolve à Compra. A rota não as chama, mas estão expostas. 🟢
- 🔴 **Marcação por item sem proteção de papel** (`007:44-45`): `UPDATE` em `requisition_items` aceito para qualquer autenticado; a marcação e o `received_by` podem ser forjados. 🟢
- 🔴 **Marcações persistem depois da devolução à Compra:** nada zera `received_at`; ao voltar a `RECEBIMENTO`, os itens aparecem recebidos e o almoxarife pode finalizar sem conferir de novo. 🟡 (não há código que as limpe; busca em `src`)
- 🔴 **Aviso de chegada e conclusão da tarefa sem olhar a conformidade** (`receipt.tsx:178-194`): em avaria, a expedição e o requisitante recebem "chegou material" e a tarefa "Receber" é fechada. 🟢
- 🟡 **Recibo sobrescrito sem histórico em `receipts`:** só `audit_logs` guarda a ocorrência anterior. 🟡
- 🟡 **`receipts.received_by` não acompanha a regravação:** o padrão `auth.uid()` só atua no `INSERT`; num `upsert` que atualiza, o responsável da primeira passagem permanece (o mesmo vale para `purchases.buyer_id`). 🟡 Não executado.
- 🟡 **Motivo sem `trim` na gravação:** o cliente valida com `trim()` mas grava o texto cru (com espaços nas pontas); o servidor aplicaria `trim`. 🟢 (`client.ts:108`, `:125`; `api.ts:64`)
- 🟡 **`notes` residual:** o estado `notes` não é limpo ao trocar de `damaged` para `ok`; o texto antigo é enviado e gravado. 🟢 (`receipt.tsx:527`, `:175`)
- 🟡 **Erro de recarga mostrado como falha do recebimento:** `setPendingItems(await …)` e `router.invalidate()` estão dentro do `try`. 🟡
- 🟡 **Erro cru ao gravar:** sem tradução de código (`42501`, `23505`, `23503`), ao contrário de `purchasing.tsx`. 🟢
- 🟡 **Consulta de itens por `in (…)`:** a lista de IDs de requisição vai na URL do PostgREST; só cresce com a fila (que é só `RECEBIMENTO`), risco baixo. 🟡
- 🟡 **Fila sem paginação:** todas as requisições em `RECEBIMENTO` de uma vez, e uma gravação por item marcado. 🟢
- 🟡 **`getCategory` duplicada** entre `client.ts` e `api.ts`, devolvendo texto com acento usado como módulo nas notificações ("produto" no lugar de "M1 — Produtos"), diferente de V4, que envia o rótulo do módulo. 🟢
- 🟡 **Cartões "Fluxo final" e "Tratativa":** textos fixos que parecem contadores; "Tratativa" não conta as devoluções. 🟢
- 🟡 **Datas das marcações no cliente:** `received_at` vem do relógio do navegador; relógio errado grava hora errada. 🟡
- 🔴 **Testes:** não há teste de `client.ts`, `api.ts` nem de `/receipt`. 🟢
- 🔴 **Cobertura:** não li `lib/requisitions.ts`, `logs/api.ts`, `analytics` e `movimentacoes` quanto a `RECEIPT_REGISTERED`, a tabela `whatsapp_notification_log` (`028`), nem se existe função SQL de recebimento; o trigger `set_audit_actor` foi lido por citação (`002`).
