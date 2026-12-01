# requisicoes-m1-produtos, Design Técnico

> Spec `design.md` da unit **M1 — Requisição de Produtos**: o COMO.
> Fontes: `src/routes/products.tsx`, `src/features/requisitions/{client,api}.ts`, `src/features/quotations/client.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/products.tsx` 🟢 |
| `validateSearch` | `editTicketNumber`, `duplicateTicketNumber` (query string), para abrir o wizard em modo de edição ou de duplicação 🟢 (`products.tsx:104`, `:363`) |
| Wizard | 3 passos: itens, entrega/urgência/justificativa, revisão 🟢 |

### Funções do cliente (browser, RLS)

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `createProductRequisitionClient` | `(input: ProductRequisitionInput)` | `{ id, ticketNumber, status }` | `INSERT` em `requisitions` via `supabaseBrowser`, depois `SELECT` da última linha do solicitante para obter o número gerado pela trigger 🟢 (`client.ts:104-162`) |
| `listProductRequisitionsClient` | `()` | `TicketRow[]` | Lista M1 para a tabela da rota 🟢 |
| `updateRequisitionClient` | `(input: UpdateRequisitionInput)` | `{ ok, edition, ticketNumber, module, resumedToQuotation }` | Envolve a server function; dispara WhatsApp `COMPRADOR_COTAR` se `resumedToQuotation` 🟢 (`client.ts:19-34`) |
| `validateOmieProductClient` | `(codigo: string)` | `{ codigo, descricao }` | Valida o código no Omie 🟢 |
| `getOmieStockPositionClient` | `(codigo: string)` | `{ estoqueFisico, estoqueReservado, estoqueDisponivel, estoqueMinimo, quantidadeMaxima }` | Só para `estoque` 🟢 |
| `validateOmieOrderClient` | `(numero: string)` | `{ numeroPedido, vendedor }` | Só para `revenda` 🟢 |
| `notifyVpClickClient` / `notifyWhatsappClient` | ver unit `whatsapp-sla-links-rapidos` e `vpclick` | `Promise` | Fire-and-forget 🟢 |

### Funções de servidor (service-role)

| Símbolo | Entrada (zod) | Saída | Observação |
|---------|---------------|-------|------------|
| `updateRequisition` | `requisitionId, title, description, justification, urgency (LOW\|MEDIUM\|HIGH\|URGENT), desiredDate?, moduleData (record), editorName` | `{ ok, edition, ticketNumber, module, resumedToQuotation }` | `POST`. Usa `supabaseRest` com service-role. **Sem token de sessão no input** 🟢 (`api.ts:12-125`) |
| `createProductRequisition` / `listProductRequisitions` | n/d | n/d | Existem em `api.ts:193` e `:201`; a rota usa as variantes `*Client` do browser. 🟡 Pode ser código morto ou legado; confirmar. |

### Forma de `module_data` (M1) 🟢

```json
{
  "items": [{
    "product_code": "string|null",
    "product_name": "string",
    "quantity": 0,
    "description": "string",
    "technical_specs": "string",
    "brand_preference": "string",
    "model_reference": "string",
    "reference_links": ["string"],
    "online_purchase_suggestion": "string",
    "photo_path": "string|null",
    "stock_snapshot": {
      "estoque_fisico": 0, "estoque_reservado": 0, "estoque_disponivel": 0,
      "estoque_minimo": 0, "quantidade_maxima": 0
    }
  }],
  "delivery_location": "string",
  "request_kind": "consumo|revenda|estoque",
  "revenda": false,
  "pedido_venda_numero": "string|null",
  "pedido_venda_vendedor": "string|null"
}
```

Colunas diretas de `requisitions` gravadas na criação: `module='M1'`, `title`, `description` (itens concatenados com `" | "`), `justification`, `urgency`, `desired_date` (primeiros 10 caracteres do ISO), `requester_name/email/department/profile_id`, `estimated_cost=null`, `status='GESTOR'`. 🟢 (`client.ts:112-130`)

> `revenda` (booleano) é redundante com `request_kind` e continua sendo gravado por compatibilidade. 🟡

## Fluxo Principal (criação)

1. O usuário clica em "Nova Requisição". O diálogo abre na **triagem de tipo** e `requestKind` fica `null` até a escolha. (`products.tsx:880-925`)
2. **Passo 1, itens.** Para cada item, o usuário preenche o rascunho (`draft*`) e chama `saveDraft`. (`products.tsx:538-585`)
   - `estoque`: `handleValidateCode` chama `validateOmieProductClient` e depois `getOmieStockPositionClient`; guarda `stockInfo`. (`:496-535`)
   - `revenda`: `handleValidateOmie` valida o pedido de venda e guarda `omieResult`. (`:607-621`)
3. `validateStep` exige ao menos 1 item e nenhum item em edição. (`:626-633`)
4. **Passo 2.** Exige data limite, local, urgência e justificativa de 10+ caracteres. (`:636-653`)
5. **Passo 3, `handleSubmit`.** (`:666-`)
   1. Reexecuta `validateStep`.
   2. Se `estoque`, bloqueia quando algum item não tem `stock_snapshot`. (`:674-683`)
   3. Para cada item com `photo_file`, faz upload no bucket `travel-docs` em `m1/<userId|anon>/<timestamp>-<rand>.<ext>`. Erro vira `console.warn`. (`:688-698`)
   4. Calcula o título (RN-03).
   5. Se `editMode`: chama `updateRequisitionClient`, mostra o ordinal da edição, reseta o formulário e navega para `/logs`. (`:719-761`)
   6. Senão: chama `createProductRequisitionClient`. (`:764-780`)
6. Pós-criação, em paralelo e sem esperar: `notifyVpClickClient({ stage: 'V1' })` e `notifyWhatsappClient({ stage: 'LIDER_CIENCIA', requesterId, requesterDepartment })`. Cada um com `.catch(console.warn)`. (`:785-805`)
7. Fecha o diálogo, `resetForm`, recarrega a lista (`listProductRequisitionsClient`) e `router.invalidate()`. (`:806-810`)

```mermaid
sequenceDiagram
  participant U as Usuário
  participant R as products.tsx
  participant O as Omie (via client)
  participant S as Supabase Storage
  participant DB as Supabase (RLS)
  participant N as VP Click / WhatsApp
  U->>R: escolhe tipo
  R->>O: valida código / estoque (estoque) ou pedido (revenda)
  U->>R: envia
  R->>S: upload de fotos (tolerante a falha)
  R->>DB: INSERT requisitions (status GESTOR, module_data)
  DB-->>R: ticket_number (trigger)
  R-)N: V1 e LIDER_CIENCIA (fire-and-forget)
```

## Fluxos Alternativos

- **Edição (`editTicketNumber`):** o efeito carrega a requisição, reidrata itens, `request_kind` (com o fallback de `revenda`) e entrega, e abre o diálogo. O envio passa por `updateRequisition` (servidor). (`products.tsx:260-340`) 🟡 Leitura parcial deste trecho.
- **Reabertura após reprovação ou devolução:** `updateRequisition` muda para `ABERTO` apenas se o último evento relevante for `APPROVAL_REJECTED` ou `QUOTATION_RETURNED_FOR_INFO`; sincroniza `requisition_items` por `product_code` e `resumedToQuotation=true` dispara o aviso ao cotador. (`api.ts:41-110`) 🟢
- **Reprovação do Gestor (`GESTOR_REJECTED`):** a edição salva, mas o status segue `REJEITADO`. Os comentários do código dizem que isso está "fora de escopo". 🟢 (`api.ts:35-37`)
- **Duplicar (`duplicateTicketNumber`):** reaproveita os dados e zera `stock_snapshot`, o que força revalidar em `estoque`. (`products.tsx:670-673`, `:314-330`) 🟡 Leitura parcial.
- **Código inválido ou erro de estoque (`estoque`):** `draftCodeValidated=false`, nome limpo, toast de erro. (`:520-531`) 🟢
- **Falha de upload:** segue sem `photo_path` (RN-16). 🟢
- **Erro no INSERT:** `friendlySupabaseError` vira `Error` e o `catch` de `handleSubmit` mostra o toast. (`client.ts:132`, `products.tsx:811-`) 🟢

## Dependências

- **Omie** (`features/stock` ou equivalente, via `*OmieClient`): valida código, posição de estoque e pedido de venda. Unit `estoque-omie`. 🟡 O módulo exato dos clients Omie não foi confirmado.
- **Supabase** (`supabaseBrowser`, `supabaseRest`): tabelas `requisitions`, `audit_logs`, `requisition_items`; bucket `travel-docs`. 🟢
- **`quotations/client.ts`**: espelha `module_data.items` em `requisition_items` na Cotação (insere faltantes, remove só os `pending` que saíram). Unit `cotacao`. 🟢 (`:115-168`)
- **`whatsapp-sla-links-rapidos`**: estágios `LIDER_CIENCIA` e `COMPRADOR_COTAR`. 🟢
- **`vpclick`**: estágio `V1`. 🟢
- **`autenticacao-e-papeis`**: `useAuth` fornece `profile`, `user` e `session`. 🟢
- **`audit-actions.ts`**: tradução de `REQUISITION_EDITED` e demais códigos. 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Criação direto do browser, sob RLS, em vez de server function | `client.ts:112` | 🟢 (ADR-002) |
| Edição por server function com service-role (permite mexer em `edition`, `status` e `audit_logs`, que o usuário não escreveria sob RLS) | `api.ts:12` | 🟡 |
| Estoque mínimo tratado como piso, sem trava de quantidade | `products.tsx:559`, CHANGELOG #127 | 🟢 |
| `stock_snapshot` zerado ao duplicar, para forçar revalidação | `products.tsx:670` | 🟢 |
| Notificações fire-and-forget, para não bloquear a criação | `products.tsx:785-805` | 🟢 |
| Reenvio vai para Cotação e não direto para Aprovação, porque a quantidade pode invalidar o preço cotado | `api.ts:29-37` | 🟢 |
| `requisition_items` populada de forma preguiçosa pela Cotação, não na criação | `quotations/client.ts:115` | 🟢 |
| Rascunho do wizard em `sessionStorage` (`vpreq_m1_v2`), sem arquivos | `products.tsx:117`, `:363-394` | 🟢 |
| Ticket e edição numerados no servidor (trigger e `edition+1`) | `client.ts`, `api.ts:30` | 🟢 |

## Estado Interno

- **React state** do wizard: `step`, `items: ItemDraft[]`, campos `draft*`, `editingIdx`, `showAddForm`, `requestKind`, `omieResult`, `pedidoNum`, `deliveryDeadline`, `deliveryLocation`, `urgencyLevel`, `justification`, `stockInfo`, `draftCodeValidated`, `editMode`, `editReqId`, `editEdition`, `isSubmitting`. 🟢
- **`sessionStorage`** `vpreq_m1_v2`: espelho serializável do estado. Dura a aba, não sobrevive a um novo login em outra aba, e `photo_file` e `photo_preview` são descartados (viram `null`). Removido em `resetForm`. 🟢 (`:211`, `:430`)
- **Banco:** `requisitions.status` começa em `GESTOR`; a máquina de estados completa está em `_reversa_sdd/state-machines.md`.

## Observabilidade

- Sem logger estruturado: `console.warn("[photo upload]", ...)` e `console.warn` nas notificações. 🟢
- Rastro de auditoria: `REQUISITION_EDITED` (`details.edition`, `actor_name = editorName`) escrito pelo servidor. 🟢
- 🔴 A **criação** de M1 não grava `audit_logs` pelo código desta unit. Os demais módulos (M2 `trips.tsx:652`, M3, M4, M5, M6) gravam `REQUISITION_CREATED` direto na rota. A server function `createProductRequisition` (`requisitions/api.ts:259`) também grava, mas a rota M1 não a usa. Hipótese 🟡: o ticket M1 pode ficar sem evento de criação no histórico, a menos que uma trigger o cubra. Verificar no banco.
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Edição que não se desliga ao cancelar:** `editMode`/`editReqId` só voltam a `false` após um envio de edição bem-sucedido (`products.tsx:757`); `resetForm` não os limpa. Cancelar uma edição e clicar "Nova Requisição" reabre o diálogo em modo de edição (título "Editando ..."), e o envio atualizaria o ticket antigo com os dados novos em vez de criar outro. Vale também para M2 e M3. Derivado da leitura, **não reproduzido**. 🟡
- 🔴 **Autorização da edição:** `updateRequisition` aceita `requisitionId` e `editorName` sem token. Qualquer chamador da server function que conheça um id poderia editar. Verificar se há proteção na borda (middleware do TanStack Start, secret, rede).
- 🔴 **Lookup do ticket recém-criado** (`client.ts:140-150`): busca a requisição M1 mais recente do solicitante. Com dois envios simultâneos, ou com `requesterProfileId` vazio (a consulta usa `""`), pode devolver o ticket errado ou nenhum. O ticket gravado está certo; só o número exibido e as notificações poderiam apontar para o ticket errado. 🟡 Risco de corrida.
- 🔴 **`createProductRequisition` / `listProductRequisitions` em `api.ts`:** código sem uso aparente na rota. Confirmar se é legado.
- 🟡 **`desired_date`:** `deliveryDeadline.slice(0,10)` usa a data em UTC do ISO. Perto da meia-noite, no fuso do Brasil, pode gravar o dia seguinte. (`client.ts:119`, `products.tsx:720`)
- 🟡 **Edição só atualiza itens por `product_code`:** itens sem código, comuns em `consumo`, não são atualizados em `requisition_items` quando o ticket volta à Cotação; ficam a cargo do sync da Cotação por chave código+descrição, que não atualiza quantidade (comentário em `api.ts:54-60`). Uma edição de quantidade em item sem código talvez não chegue à cotação.
- 🟡 **Pedido de venda sem trava** em `revenda` (ver requirements, lacuna 1).
- 🟡 Fotos no bucket `travel-docs` (nome herdado de M2). Mesmo bucket para dois fins; política de acesso não verificada.
