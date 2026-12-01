# cotacao, Design Técnico

> Spec `design.md` da unit **V2 — Cotação**: o COMO.
> Fontes lidas: `src/features/quotations/client.ts` e `api.ts` (por inteiro), `src/routes/quoting.tsx` (por inteiro, `:1-1763`), `src/features/admin/api.ts::getTierThresholds` (`:90-103`), `src/lib/approval.ts`, `src/lib/number.ts`, `src/components/access-guard.tsx`, `database/001`, `002` (políticas de `requisitions`, `quotations`, `approvals`), `007`, `023`, `025`, `033`, `035` (trecho do SLA).
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/quoting.tsx`, rota `/quoting` 🟢 |
| Título | "V2 Cotação — VPRequisições" 🟢 (`:96-104`) |
| Proteção | `<AccessGuard roles={["admin","comprador","cotador"]}>`; sem permissão mostra "Acesso restrito" 🟢 (`:789`, `access-guard.tsx`) |
| Sessão | `useAuth().session`; a carga da fila só roda com sessão 🟢 (`:204-208`) |
| Telas | Fila + 4 cartões de contagem + filtros; diálogo padrão (3 fases) + confirmação; diálogo de itens (viagem **ou** fracionada); diálogo de devolução; diálogo de correção 🟢 |

### Tipos principais 🟢

| Tipo | Campos |
|------|--------|
| `QuotationQueueItem` | `requisitionId`, `quotationId` (ou `null`), `ticketNumber`, `title`, `urgency`, `module`, `requesterNotes` (= `justification`), `status`, `suppliers[]`, `winCriteria`, `travelItems?`, `description?`, `moduleData?` (`api.ts:91-105`) |
| `SupplierEntry` | `id?`, `name`, `price` (texto), `deadline`, `notes`, `proposalReceived`, `isWinner?`, `itemId?` |
| `TravelItem` | `id`, `itemType` (`voo`/`hotel`/`carro`/`produto`), `description`, `status`, `sortOrder`, `productCode?`, `quantity?`, campos do vencedor (`supplier*`), `bids[]` (todas as propostas do item) |
| `M2ItemQuote` | `itemId`, `itemType`, `supplierName`, `price` (número, **total da linha**), `deadline`, `notes` |
| `ItemBidPayload` | `id?`, `itemId`, `itemType: 'produto'`, `supplierName`, `price` (**unitário × quantidade**), `deadline`, `notes`, `isWinner` |
| `CorrectableQuotationItem` | `requisitionId`, `quotationId`, `approvalId`, `ticketNumber`, `title`, `module`, `totalValue`, `approvalLevel`, `decidedAt`, `winners[]` |
| `WinCriteria` | `price` \| `deadline` \| `price_deadline` |
| `QuotationStatus` | `pending`, `quoting`, `awaiting_proposals`, `selecting_winner`, `completed` |

### Funções do cliente (`client.ts`, `supabaseBrowser`, sob RLS) 🟢

| Símbolo | Efeito | Observação |
|---------|--------|------------|
| `listQuotationQueueClient()` | Lê `requisitions` em `ABERTO`/`COTAÇÃO`, `quotations`, `quotation_suppliers`, `requisition_items` | **Escreve**: cria itens de M2 e de M1 que faltam e apaga itens M1 pendentes que saíram do `module_data` (RN-08) |
| `saveQuotationSuppliersClient(reqId, suppliers)` | `ensureQuotation(awaiting_proposals)` → `syncSuppliers` → requisição `COTAÇÃO` → `QUOTATION_STARTED` | Compensa com `quotations.status='pending'` se a sincronização falhar |
| `saveQuotationProposalsClient(quotationId, suppliers)` | `syncSuppliers` + `quotations.status='selecting_winner'` | Sem auditoria |
| `finalizeQuotationClient(reqId, quotationId, supplierId, winCriteria)` | Vencedor, alçada, `quotations` concluída, requisição `APROVAÇÃO`, `approvals` por `upsert`, `WINNER_SELECTED`, `APPROVAL_REQUESTED` | Vencedor com `price` nulo falha: "Fornecedor vencedor inválido…" |
| `saveM2QuoteClient(reqId, itemQuotes)` | `saveItemQuotes(..., "M2_QUOTE_COMPLETED")` | Um vencedor por item |
| `saveM1ItemBidsClient(reqId, bids)` | Fracionada: propostas, vencedores, `approval_items`, `M1_ITEMS_QUOTE_COMPLETED` | Exige ao menos um vencedor |
| `returnQuotationForInfoClient(reqId, reason)` | `INSERT` `QUOTATION_RETURNED_FOR_INFO`, depois `requisitions.status='REJEITADO'` | Auditoria **antes**, e falha dela **propaga** |
| `listCorrectableQuotationsClient()` | `approvals` `approved` + `requisitions` em `COMPRA` + vencedores | Sem `LIMIT` |
| `correctQuotationPriceClient(reqId, corrections, reason)` | Atualiza preços, `approval_items`, `requisition_items`, `approvals`, `requisitions`; duas auditorias | Devolve `{ newTotal, newApprovalLevel }` |
| `ensureQuotation(reqId, status)` (interna) | Cria ou reaproveita `quotations` (1 por requisição) | `started_at` só quando estava `pending` |
| `syncSuppliers(quotationId, suppliers)` (interna) | Apaga os ausentes, `upsert` dos demais com `is_winner=false` | Só envia `id` se já existe |

### Server functions (`api.ts`, service role) 🟢

| Função | Método | Validação (zod) | Uso |
|--------|--------|-----------------|-----|
| `listQuotationQueue` | GET | — | **Sem chamador** |
| `saveQuotationSuppliers` | POST | `requisitionId: uuid`, `suppliers: 1..3` | Importada por `quoting.tsx`, **não chamada** |
| `saveQuotationProposals` | POST | `quotationId: uuid`, `suppliers: 1..3` | Importada, **não chamada** |
| `returnQuotationForInfo` | POST | `reason: 1..1000` | **Sem chamador** |
| `finalizeQuotation` | POST | `requisitionId`, `quotationId`, `supplierId: uuid`, `winCriteria` | Importada, **não chamada** |

Nenhuma verifica sessão ou papel. 🟢 (`api.ts:302-535`) A versão do servidor **não** tem `saveM2Quote`, `saveM1ItemBids`, correção de preço nem sincronização de itens.

### Modelo de dados 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `quotations` | `id`, `requisition_id` (`UNIQUE`, `on delete cascade`), `win_criteria text`, `status quotation_status`, `winner_supplier_id`, `buyer_id`, `started_at`, `completed_at`, `updated_at` (trigger) |
| `quotation_suppliers` | `id`, `quotation_id` (cascade), `supplier_name`, `price numeric(12,2)`, `deadline date`, `notes`, `proposal_received`, `is_winner`, `item_id` (FK para `requisition_items`, migração 007) |
| `requisition_items` | `id`, `requisition_id` (cascade), `item_type` (`voo`/`hotel`/`carro`/`produto`), `description`, `status` (`pending`, `quoted`, `approved`, `rejected`, `purchased`), `sort_order`, `product_code`, `quantity` (migração 023) |
| `approvals` | `id`, `requisition_id` (`UNIQUE`), `quotation_id`, `approval_level` (1 a 3), `total_value`, `decision`, `approver_id`, `decided_at` |
| `approval_items` | `id`, `approval_id`, `item_id`, `item_type`, `supplier_name`, `price`, `decision`, `decided_at`, `UNIQUE (approval_id, item_id)` |
| `settings` | `tier1_max`, `tier2_max` (texto numérico) |

A restrição `UNIQUE (quotation_id, item_id)` foi criada na migração 011 e **removida** na 029 para permitir várias propostas por item. 🟢

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `quotations`, `quotation_suppliers` (todas as operações) | `admin`, `comprador`, `cotador` (`033`) |
| `approvals` `INSERT` | `admin`, `comprador`, `cotador` (`033`) |
| `approvals` `UPDATE` | `admin`, `aprovador`, só com `decision='pending'` (`002`); `admin`, `comprador`, só de `approved` para `pending` (`025`, `approvals_reopen_comprador`); trigger `enforce_approvals_reopen_transition` impede mudar valor, nível ou decisão sem voltar a `pending` |
| `requisitions` `UPDATE` | `cotador` em `ABERTO`/`COTAÇÃO` (`033`); `admin` e `comprador` em `ABERTO`/`COTAÇÃO`/`COMPRA`/`RECEBIMENTO` (`002:230-240`) |
| `requisition_items` | `SELECT` livre aos autenticados; `INSERT` e `UPDATE` a qualquer autenticado (`auth.uid() is not null`); `DELETE` só de itens `pending` (`007`, `023`) |
| `approval_items` | `SELECT`, `INSERT` e `UPDATE` a qualquer autenticado (`007`) |

### Alçada 🟢

```text
getApprovalLevelForValue(total, t):
  total <= t.tier1_max  → 1
  total <= t.tier2_max  → 2
  caso contrário        → 3
padrão: tier1_max = 1500, tier2_max = 3500
```

O cliente lê `settings` em `getTierThresholds` (erro propaga; `??` só cobre ausência, **não** `NaN`). O servidor usa `fetchTierThresholds` (erro cai nos padrões; `Number.isFinite` trata `NaN`). 🟢 (`admin/api.ts:90-103`, `api.ts:142-159`)

## Fluxo Principal

### A. Modo padrão (M1 de um item, M3 a M6)

1. `openQuotation` define `selectedItem`, os fornecedores salvos (ou um vazio), a fase inicial (`getInitialPhase`: `selecting_winner` → vencedor; `awaiting_proposals` ou `quoting` → propostas; senão fornecedores) e o vencedor já gravado. (`quoting.tsx:343-349`)
2. **Fornecedores:** até 3 nomes. `advanceToProposals` chama `saveQuotationSuppliersClient`, atualiza a fila e passa à fase 2. (`:432-462`)
3. **Propostas:** "Proposta recebida", preço, prazo e observações. `advanceToWinner` chama `saveQuotationProposalsClient` e passa à fase 3. (`:464-498`)
4. **Vencedor:** critério e clique no fornecedor; "Finalizar Cotação" abre a confirmação. (`:1141-1273`)
5. `handleConfirmWinner` chama `finalizeQuotationClient`, notifica VP Click `V2` e WhatsApp `APROVACAO_PENDENTE`, fecha o diálogo e recarrega a fila. (`:500-546`)

```mermaid
stateDiagram-v2
  [*] --> pending: requisição ABERTO sem cotação
  pending --> awaiting_proposals: "Enviar para Cotação" (+ QUOTATION_STARTED, requisição COTAÇÃO)
  awaiting_proposals --> selecting_winner: "Selecionar Vencedor" (propostas gravadas)
  selecting_winner --> completed: "Confirmar e Enviar ao V3" (+ aprovação pendente, requisição APROVAÇÃO)
  awaiting_proposals --> pending: falha ao gravar fornecedores (compensação)
  completed --> [*]
```

🟡 `quoting` não aparece no fluxo padrão; só vale como derivação de uma requisição `COTAÇÃO` sem cotação.

### B. Viagem (M2)

1. `openQuotation` carrega os preços já gravados por item e abre o diálogo de viagem. (`:269-289`)
2. `handleM2Submit` valida fornecedor e valor maior que zero em todos os itens. (`:556-576`)
3. `saveM2QuoteClient` → `saveItemQuotes`: cotação `completed`, um `quotation_suppliers` vencedor por item, total, alçada, `approvals` por `upsert`, `approval_items` por `upsert (approval_id,item_id)`, itens `quoted`, requisição `APROVAÇÃO`, `M2_QUOTE_COMPLETED`. (`client.ts:833-962`)
4. Notificações `V2` e `APROVACAO_PENDENTE` com o total. (`quoting.tsx:589-607`)

### C. Fracionada (M1 com 2+ itens)

1. `openQuotation` reconstrói até 3 nomes a partir de todas as propostas, os slots de preço unitário (`preço / quantidade`) e o vencedor de cada item; abre na fase "propostas" se já havia nomes. (`:291-341`)
2. **Fornecedores** → **Propostas por item** (preço unitário e prazo) → **Vencedor por item** (clique, ou "Selecionar automaticamente"). (`:1300-1545`)
3. `handleM1BidsSubmit` monta `bidsPayload` com `preço = unitário × quantidade` e `isWinner` por item; chama `saveM1ItemBidsClient`. (`:706-741`)
4. `saveM1ItemBidsClient`: cotação `completed`; apaga propostas ausentes; `upsert` de todas; total só dos vencedores; alçada; `approvals`; `approval_items` só dos vencedores; itens vencedores `quoted`; requisição `APROVAÇÃO`; `M1_ITEMS_QUOTE_COMPLETED`. (`client.ts:984-1114`)
5. Notificações `V2` e `APROVACAO_PENDENTE` com o total dos vencedores. (`:743-760`)

### D. Devolver ao solicitante

1. "Devolver" abre o diálogo; o motivo é obrigatório. (`:393-401`, `:1654-1688`)
2. `returnQuotationForInfoClient`: auditoria `QUOTATION_RETURNED_FOR_INFO` (com `details.reason`); só depois `requisitions.status='REJEITADO'`. (`client.ts:441-462`)
3. WhatsApp `REQUISITANTE_DEVOLVIDO_INFO` com o motivo; fila recarregada. (`quoting.tsx:403-430`)

### E. Corrigir preço depois da aprovação

1. A página carrega `listCorrectableQuotationsClient` junto com a fila e depois de cada correção. (`quoting.tsx:200-208`)
2. "Corrigir preço" abre o diálogo com um campo por vencedor (preço atual com vírgula) e o novo total ao vivo. (`:210-218`, `:262-267`, `:1690-1759`)
3. `correctQuotationPriceClient`: valida; confere `COMPRA` e aprovação `approved`; busca todos os vencedores; calcula mudanças e novo total e nível; atualiza `quotation_suppliers`, `approval_items` e `requisition_items` quando há item; zera a aprovação; requisição `APROVAÇÃO`; duas auditorias. (`client.ts:691-831`)
4. WhatsApp `APROVACAO_PENDENTE` com o novo total. (`quoting.tsx:243-251`)

## Fluxos Alternativos

- **Reabrir uma cotação em andamento:** a fase inicial vem do status (`getInitialPhase`), o vencedor já gravado volta selecionado e as propostas aparecem preenchidas. 🟢
- **Voltar de fase:** só muda a tela; nada é desfeito. 🟢
- **Remover um fornecedor selecionado como vencedor:** zera o vencedor; se o removido vinha antes dele, o índice recua. 🟢 (`quoting.tsx:356-360`)
- **Requisição devolvida e reenviada:** a requisição volta a `ABERTO` e reaparece na fila; a cotação existente é **reaproveitada** (1 por requisição) com os fornecedores antigos. 🟡 (`ensureQuotation`; o reenvio vive em `requisicoes-m1-produtos`)
- **Itens M2 ausentes** (requisição antiga): a fila cria os itens (`auto-heal`); se mesmo assim não houver, o diálogo diz "Nenhum item encontrado…" e o botão fica desabilitado. 🟢
- **Item M1 removido pelo gestor na 2ª edição:** o item pendente é apagado na próxima leitura da fila; item já cotado ou aprovado permanece. 🟢
- **Proposta sem valor na fracionada:** o slot em branco é ignorado; um vencedor que aponta para uma proposta inválida é recusado ao finalizar. 🟢 (`quoting.tsx:697-704`)
- **Falha de notificação:** só `console.warn`. 🟢
- **Falha de auditoria de vencedor, de correção ou de itens `quoted`:** só `console.warn`; falha das demais escritas lança erro com `friendlySupabaseError`. 🟢
- **Fila vazia:** "Nenhuma requisição aguardando cotação neste momento." ou "Nenhum resultado para os filtros atuais." 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions`, `quotations`, `quotation_suppliers`, `requisition_items`, `approvals`, `approval_items`, `audit_logs`, `settings`. 🟢
- **`supabaseRest` / `createServerFn`** (`api.ts`): versão do servidor, sem uso. 🟢
- **`features/admin/api::getTierThresholds`**: limites de alçada. 🟢
- **`lib/approval`**: `getApprovalLevelForValue`, `DEFAULT_TIER_THRESHOLDS`. 🟢
- **`lib/number::parseBRLNumber`**: leitura de preço (`"1.234,56"`, `"1234.56"`, `R$`). 🟢
- **`lib/m5-freight-summary::getM5SummaryItems`**: resumo de M5 na cotação padrão. 🟢
- **`features/vpclick/client::notifyVpClickClient`** (estágio `V2`) e **`features/whatsapp/client::notifyWhatsappClient`** (`APROVACAO_PENDENTE`, `REQUISITANTE_DEVOLVIDO_INFO`). 🟢
- **`features/auth/auth-context`** (`useAuth`) e **`components/access-guard`**. 🟢
- **`features/comando/types::JsonValue`** (tipo de `module_data`; acoplamento herdado de M7). 🟢
- **`@tanstack/react-router`** (`useRouter().invalidate`, `Link` para `/movimentacoes?ticket=`). 🟢
- **UI:** `Card`, `Badge`, `Button`, `Input`, `Label`, `Textarea`, `Select`, `Dialog`; `lucide-react`; `sonner`. 🟢
- **Unidades consumidoras:** `aprovacao` (lê `approvals`, `approval_items`), `compra` (lê vencedores), `movimentacoes` (lê `QUOTATION_RETURNED_FOR_INFO`), `requisicoes-m1-produtos` (reenvio restaura `ABERTO`), `whatsapp-sla-links-rapidos` e `central-eventos` (SLA de 72 h em `COTAÇÃO`). 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Uma cotação por requisição (`UNIQUE requisition_id`), reaproveitada | `001:99`, `client.ts:266-282` | 🟢 |
| Três modos de cotar (padrão, viagem, fracionada) escolhidos pelo módulo e pelos itens | `quoting.tsx:269-349` | 🟢 |
| Cotação por item reaproveita a máquina de M2 (`requisition_items`, `item_id`, `approval_items`) em M1 multi-itens | `023` (cabeçalho), `client.ts:70-79` | 🟢 |
| Aprovação **única** com alçada pelo **total**; aprovador corta itens | `client.ts:977-983`, `:1033` | 🟢 |
| Várias propostas por item: remoção da unicidade `(quotation_id,item_id)` | `029`, `client.ts:841-856` | 🟢 |
| `is_winner` marca a escolhida; todas as propostas ficam guardadas | `client.ts:1009-1010` | 🟢 |
| Até 3 fornecedores, limite só na tela e no zod do servidor | `quoting.tsx:352`, `api.ts:118` | 🟢 |
| Alçada configurável no Admin (`settings`) com padrão 1.500 e 3.500 | `approval.ts:3`, `admin/api.ts:90-103` | 🟢 |
| `upsert onConflict requisition_id` em `approvals` (re-finalizar troca o vencedor sem violar a unicidade) | `client.ts:520-535` | 🟢 |
| Gravar `QUOTATION_RETURNED_FOR_INFO` antes de mudar o status | `client.ts:433-440`, `api.ts:426-429` | 🟢 |
| Devolver reutiliza `REJEITADO`; o marcador distingue a origem | `client.ts:433-436` | 🟢 |
| Correção de preço reabre a aprovação e **não** apaga a compra (ADR-014) | `client.ts:685-690`, `025` | 🟢 |
| Trigger no banco garante que aprovação decidida só mude voltando a `pending` | `025` | 🟢 |
| `INSERT` seguido de `SELECT` separado por causa da política de leitura | `client.ts:292` (comentário) | 🟢 |
| `id` sempre presente em `upsert` em lote | `client.ts:857-860`, `:1011-1013` | 🟢 |
| Fila "auto-repara" itens na leitura | `client.ts:93-170` | 🟢 |
| Critério de vitória como rótulo (registrado, não aplicado) | `client.ts:499-501`, `quoting.tsx:661-691` | 🟢 |
| Versão do servidor mantida em paralelo, sem uso | `api.ts`, `quoting.tsx:46-53` | 🟢 |
| Preço de M2 como **total da linha**; de M1, **unitário × quantidade** | `quoting.tsx:269-289`, `:733` | 🟢 |

## Estado Interno

- **Fila:** `queue`, `search`, `moduleFilter`, `urgencyFilter`. 🟢 (`:161-164`)
- **Padrão:** `selectedItem`, `suppliers`, `phase`, `winnerIndex`, `winCriteria`, `confirmDialog`, `isSaving`. 🟢 (`:165-171`)
- **Viagem e fracionada** (compartilham o diálogo e o estado `m2Item`): `m2Item`, `m2Quotes` (por item), `isM2Saving`; fracionada: `m1Phase`, `m1Suppliers` (3 nomes), `m1Bids` (por item, slots por fornecedor), `m1Winners` (índice por item), `m1WinCriteria`. 🟢 (`:173-186`)
- **Devolução:** `returnItem`, `returnReason`, `isReturning`. **Correção:** `correctableQueue`, `correctItem`, `correctPrices` (texto por vencedor), `correctReason`, `isCorrecting`. 🟢 (`:188-198`)
- **Derivados:** `canAdvanceToProposals`, `allProposalsReceived`, `canAdvanceM1ToBids`, `canAdvanceM1ToWinners`, `canFinalizeM1`, `hasDuplicateM1SupplierNames`, `correctedTotal`, `filteredQueue`. 🟢
- **Persistência:** nenhuma em `sessionStorage`; o progresso vive no banco (a cada avanço de fase) e se perde na tela se o usuário fechar antes de avançar. 🟢
- **Efeito de carga:** `useEffect([session])` carrega a fila e a lista de correção. 🟢 (`:204-208`)
- **Duplo diálogo:** viagem e fracionada usam o mesmo `m2Item` e o mesmo `Dialog`; `isM1Fractioned = m2Item?.module !== "M2"`. 🟢 (`:548`)

## Observabilidade

- Rastro do negócio em `audit_logs`: `QUOTATION_STARTED`, `WINNER_SELECTED`, `APPROVAL_REQUESTED`, `M2_QUOTE_COMPLETED`, `M1_ITEMS_QUOTE_COMPLETED`, `QUOTATION_RETURNED_FOR_INFO`, `QUOTATION_PRICE_CORRECTED`. 🟢
- Todas gravadas **pelo navegador** (sem ator explícito; depende de `audit_logs.actor` por padrão do banco); detalhes incluem valores, nível e fornecedores; a correção grava o antes e o depois. 🟢 🟡 como o ator é preenchido não foi lido.
- `console.warn("[audit_logs] … failed")`, `[requisition_items] status update failed`, `.catch(console.warn)` nas notificações. 🟢
- Erros de usuário via `toast` (`error.message` ou `friendlySupabaseError`). 🟢
- A tela de Movimentações lê `QUOTATION_RETURNED_FOR_INFO`; a Central de Eventos e o SLA leem o status `COTAÇÃO` (meta de 72 h na migração 035). 🟡

## Riscos e Lacunas

- 🔴 **Correção de preço e o cotador:** a tela deixa o `cotador` abrir a correção. Para ele, as políticas permitem alterar `quotation_suppliers`, `approval_items` e `requisition_items`, mas **não** reabrir `approvals` (só `admin`/`comprador`) nem atualizar a requisição em `COMPRA` (só `admin`/`comprador`). Um `UPDATE` bloqueado por RLS **não retorna erro**; o código segue e grava as duas auditorias. Resultado possível: preços novos, aprovação antiga e requisição ainda em `COMPRA`. 🟡 (inferido das políticas; não executado)
- 🔴 **Server functions de cotação sem sessão:** `finalizeQuotation`, `saveQuotationSuppliers` e `saveQuotationProposals` escrevem com service role sem checar papel ou dono; qualquer chamada direta à rota de server function pode mudar status e criar aprovação. A rota as importa sem usá-las. 🟢
- 🔴 **Sem transação:** `finalizeQuotationClient` faz até 9 escritas em sequência (reset de vencedores, vencedor, cotação, requisição, aprovação, duas auditorias); `saveM1ItemBidsClient`, 10; a correção, até 8. Uma falha no meio deixa, por exemplo, a requisição em `APROVAÇÃO` sem aprovação, ou a cotação `completed` sem aprovação. A fila não tem tela de reparo. 🟢
- 🟡 **Valor da aprovação por item pode divergir:** `approval_items` guarda o preço por item; `approvals.total_value` guarda o total; a correção de preço recalcula o total somando todos os vencedores, mas só atualiza `approval_items` dos itens alterados. 🟡 (`client.ts:735-780`)
- 🟡 **Critério de vitória não aplicado e não gravado na fracionada:** `win_criteria` fica nulo; relatórios que o leiam não terão dado de M1 fracionado e de M2. 🟢
- 🟡 **Leitura com escrita:** `listQuotationQueueClient` insere e apaga linhas; em duas abas, os inserts de itens podem duplicar (não há unicidade por `requisition_id`+`item_type`+`description`). Para M2 há `sort_order` fixo, mas nada impede dois `voo`. 🟡
- 🟡 **Chave de item M1 frágil:** itens de mesmo código e descrição colidem; a sincronização pode considerar "existente" um item que é outro. 🟡 (`client.ts:120-135`)
- 🟡 **Preço M1 ida e volta:** a tela grava `unitário × quantidade` e, ao reabrir, divide por quantidade; `parseFloat`, `numeric(12,2)` e a divisão podem mudar a última casa. 🟡
- 🟡 **`parseBRLNumber` com milhar sem vírgula:** `"1.234"` é lido como 1234 (milhar) e `"12.345"` também; um preço digitado como `"1.500"` no modo padrão vira 1500, intencionalmente. Fora do modo padrão a tela usa `type="number"`/`parseFloat`, que lê `"1.5"` como 1,5. Dois entendimentos de ponto no mesmo módulo. 🟡 (`number.ts:15-34`, `quoting.tsx:1396`, `:1587`)
- 🟡 **Preço inválido no modo padrão:** `allProposalsReceived` só exige texto não vazio; um texto que `parseBRLNumber` rejeita grava `price = null`, e a finalização falha só no fim com "Fornecedor vencedor inválido…". 🟡
- 🟡 **`QUOTATION_STARTED` com `old_status` fixo `ABERTO` e repetido** a cada avanço da fase 1; reabrir uma cotação já em `COTAÇÃO` e salvar de novo grava outro evento com `ABERTO → COTAÇÃO` inexistente. 🟢 (`client.ts:382-390`)
- 🟡 **Contadores sem `quoting`:** itens nesse estado não aparecem em nenhum cartão (RN-04). 🟢
- 🟡 **Limites de alçada em dois caminhos** (RN-21, `NaN`): o cliente pode classificar tudo como nível 3 se `settings` trouxer texto não numérico. 🟡
- 🟡 **`approval_level` do cliente e do servidor com a mesma regra, em duas cópias** (`approval.ts` é única; as leituras dos limites diferem). 🟢
- 🟡 **Notificação com valor do texto:** no modo padrão, `totalValue` vem de `parseBRLNumber(winner.price)`; texto inválido avisa o aprovador com valor 0. 🟢 (`quoting.tsx:536`)
- 🟡 **`requesterName` vazio** nas notificações. 🟢
- 🟡 **Tela de viagem sem contexto da viagem:** o cotador de M2 vê só "Passagem Aérea", "Hospedagem", "Locação de Carro"; as datas, origem, destino e passageiro estão em `module_data` e não aparecem (RN-50). O cotador de M3, M4 e M6 também não vê os dados do pedido. 🟡
- 🟡 **`getM5SummaryItems` chamado duas vezes por renderização** (condição e `map`). 🟢 (`quoting.tsx:978-984`)
- 🟡 **Sem confirmação ao descartar progresso na tela:** fechar o diálogo da fracionada sem finalizar descarta os preços digitados na fase 2 (só as fases salvas persistem; a fracionada só grava ao final). 🟡 (`quoting.tsx:383-391`, `client.ts:984-1114`)
- 🔴 **Sem testes** de cotação (`workflows.test.tsx` só confere uma lista de status). 🟢
- 🔴 **Cobertura:** não li `lib/m5-freight-summary.ts` por inteiro, o ator em `audit_logs`, as telas de Aprovação e Compra que consomem o resultado, nem `database/029` por inteiro.
