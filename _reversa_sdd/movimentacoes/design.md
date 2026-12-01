# movimentacoes, Design Técnico

> Spec `design.md` da unit **Movimentações**: o COMO.
> Fontes lidas: `src/routes/movimentacoes.tsx` em `:1-420`, `:842-2000`, `:2195-2285`; por amostragem `:420-842`, `:2000-2195`, `:2285-2422`. Conferidos: `lib/requisitions.ts`, `lib/csv.ts`, `features/requisitions/api.ts:128-152`, `client.ts:36`, `app-sidebar.tsx`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/movimentacoes` | `src/routes/movimentacoes.tsx` | Qualquer usuário logado (sem `AccessGuard`); menu só para `admin` | `validateSearch`: `ticket?: string`, `module?: string`; título "Movimentações — VPRequisições". 🟢 |

### Chamadas de dados

| Chamada | Tipo | Alvo | Observação |
|---------|------|------|------------|
| `getLogsOverview({accessToken, entriesLimit})` | server function, chave de serviço | pacote de eventos, `ticketMeta`, ativos | Ver `auditoria-e-logs`; sem papel. 🟢 |
| `supabaseBrowser.from("requisitions"…).maybeSingle()` | cliente, RLS | detalhe por `ticket_number` | 🟢 |
| `quotations` (+ `quotation_suppliers`), `approvals`, `purchases`, `receipts` | cliente, RLS, `.maybeSingle()` | por `requisition_id` | Erros não lidos. 🟢 |
| `audit_logs` | cliente, RLS | por `ticket_number`, crescente | 🟢 |
| `storage.from(bucket).createSignedUrl(path, 3600)` | cliente | anexos e fotos | Balde padrão `travel-docs`. 🟢 |
| `deleteRequisitionClient(requisitionId)` → `deleteRequisition` | server function | `DELETE requisitions?id=eq.<id>` | Admin conferido no servidor. 🟢 |
| `generateAndSaveRequisitionPdf(ticket)` | cliente | PDF + Storage | Ver unit `pdf`. 🟢 |

### Navegação de saída

| Destino | Quando | Parâmetros |
|---------|--------|------------|
| `MODULE_ROUTES[módulo]` (`/products`, `/trips`, `/services`, `/maintenance`, `/freight`, `/rental`) | "Editar", "Corrigir a pendência e reenviar" | `search: { edit: <ticket> }` |
| idem | "Duplicar" | `search: { duplicate: <ticket> }` |

### Tipos e símbolos

| Símbolo | Assinatura | Observação |
|---------|-----------|------------|
| `LiveTicketDetail` | interface (ticket, edição, módulo, status, textos, fornecedores, aprovação, compra, recebimento, `ticket_audit_logs`, `module_data`) | Datas já como **texto `pt-BR`**. 🟢 |
| `ExportFormat` / `ExportResponse` | `"PDF" \| "CSV" \| "JSON"` / `{download_url, expires_at, file_size_bytes, generated_at}` | 🟢 |
| `StatusQuickFilter` | `"Todos" \| "OPEN" \| "COTAÇÃO" \| "APROVAÇÃO" \| "CONCLUÍDO"` | 🟢 |
| `mapActionToDescription` | `(action, details) → string` | Rótulo + fornecedores + motivo. 🟢 |
| `matchesQuickFilter` | `(status, filter) → boolean` | 🟢 |
| `slaBadge`, `slaIcon`, `metricColor` | componentes/funções de apresentação | `metricColor` e `formatMetricAvg` **sem uso** visto nesta rota (copiados do Monitor). 🟡 |
| `formatSla` | `(horas) → "X dias Yh"` | Cópia da do Monitor. 🟢 |
| `StorageFileLink`, `StoragePhoto` | componentes | URL assinada de 1 h. 🟢 |
| `ModuleDataSection` | `({module, data})` | Blocos por módulo (M1 tabela; M5 com rótulos). 🟡 |
| `MovimentacoesPage` | componente | ~1 580 linhas; toda a lógica. 🟢 |

### Estado da página (🟢 `:846-857`, `:1022-1029`)

`search`, `moduleFilter`, `stageFilter`, `slaFilter`, `statusQuickFilter`, `expandedTicket`, `selectedTicket`, `overview`, `entriesLimit` (200), `logsLoading`, `liveDetail`, `detailLoading`, `deleteConfirmOpen`, `deleteLoading`, `exportDialogOpen`, `exportTicketId`, `exportFormat`, `exportIncludeMetadata`, `exportLoading`, `exportResult`.

## Fluxo Principal

1. A página monta; se `?ticket=` vem, preenche a busca e define `selectedTicket`; se `?module=`, define o filtro de módulo. 🟢 (`:862-873`)
2. Com sessão, chama `getLogsOverview` com `entriesLimit` e repete a cada 60 s em silêncio; refaz ao mudar o limite. 🟢 (`:875-897`)
3. Filtra os eventos (módulo, etapa, SLA, busca) → agrupa por ticket → aplica o status rápido sobre o `ticketMeta` → lista de ids. 🟢 (`:1389-1418`)
4. Calcula as contagens dos quatro cartões sobre **todo** o `ticketMeta`. 🟢 (`:1423-1435`)
5. Cada linha de ticket: pior SLA, último evento, pendência (`pendencyOf`), título e solicitante; clique expande a linha do tempo em ordem cronológica. 🟢 (`:1573-1737`)
6. "Ver detalhes do ticket" define `selectedTicket`; o efeito lê a requisição e, em paralelo, cotação, aprovação, compra, recebimento e trilha; converte datas para texto e grava `liveDetail`. 🟢 (`:900-1018`)
7. O painel desenha cabeçalho, quadro de recusa (se `REJEITADO`), botões, V1, dados do módulo, V2 a V5 e histórico. 🟢 (`:1757-2227`)
8. **Exportar:** `handleOpenExport(ticket|"__ALL__")` abre o diálogo; `handleExport` monta o conteúdo (JSON, CSV `;` ou PDF), cria um `Blob` com BOM, dispara o download por âncora e guarda o resultado (link de 30 min; PDF de 1 h). 🟢 (`:1031-1381`)
9. **Excluir:** diálogo de confirmação → `deleteRequisitionClient` → toast, fecha o painel, remove o ticket de `entries`, `activeTickets` e `bottlenecks` em memória. 🟢 (`:1040-1063`)
10. **Editar/Duplicar/Corrigir:** fecha o painel e navega à tela do módulo com `edit` ou `duplicate`. 🟢 (`:1065-1083`)

## Fluxos Alternativos

- **Sem sessão:** nenhuma chamada. 🟢
- **Ticket do `?ticket=` inexistente ou invisível pela RLS:** painel "Ticket não encontrado". 🟢
- **Detalhe ainda carregando:** spinner e título oculto para leitor de tela. 🟢
- **Requisição sem rota de módulo (`MODULE_ROUTES`):** "Duplicar" e o atalho da recusa não aparecem; "Editar" aparece e **não faz nada**. 🟢 (`:1066-1068`, `:1835`, `:1869`)
- **Exportar PDF da lista:** toast de erro, sem arquivo. 🟢
- **Falha no PDF:** toast com a mensagem. 🟢
- **Falha na exclusão:** toast com a mensagem; o painel continua. 🟢
- **Falha de carga da lista:** `console.error`; tela vazia ("Nenhum registro encontrado"). 🟢
- **Falha no detalhe:** sem `catch`; painel fica em "Ticket não encontrado" e a promessa rejeita sem tratamento. 🟢
- **Mais eventos que o limite:** botão "Carregar mais eventos (N de M)". 🟢
- **Anexo sem URL assinada:** o componente devolve `null` (some). 🟢
- **Foto com erro de carga:** volta a `url = null` (some). 🟢

## Dependências

- `@tanstack/react-router` (`createFileRoute`, `useRouter`, `Route.useSearch`). 🟢
- `@/lib/supabase-browser`: leituras do detalhe e Storage, com RLS. 🟢
- `@/features/logs/api` (`getLogsOverview`, `LogsPayload`, `LogsEntry`): pacote de eventos. 🟢
- `@/lib/audit-actions` (`actionLabel`): rótulos. 🟢
- `@/lib/requisitions` (`pendencyOf`, `PENDENCY_TONE_CLASS`, `MODULE_ROUTES`, `OPEN_STATUSES`). 🟢
- `@/features/requisitions/client` (`deleteRequisitionClient`) e `api` (`deleteRequisition`). 🟢
- `@/features/pdf/client` (`generateAndSaveRequisitionPdf`). 🟢
- `@/lib/csv` (`csvRow`), `@/lib/excel-table` (`excelTable`), `@/lib/auth-token-client`, `useAuth` (`session`, `user`, `hasRole`). 🟢
- UI: `Card`, `Badge`, `Button`, `Input`, `Select`, `Sheet`, `Dialog`, `RadioGroup`, `Label`, `Checkbox`, `Progress`; `lucide-react`; `sonner` (toast). 🟢
- Tabelas: `requisitions`, `quotations`, `quotation_suppliers`, `approvals`, `purchases`, `receipts`, `audit_logs`; balde `travel-docs`, `requisition-pdfs`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Investigação separada do monitor: lista aqui, métricas em `/logs` | `logs.tsx:20-23` | 🟢 |
| Lista a partir do pacote do servidor (chave de serviço); detalhe direto do banco com RLS | `:881`, `:909` | 🟢 |
| Tudo (filtros, exportação, carga, tela) dentro de um só componente de rota | `:842-2420` | 🟢 |
| Exportação 100 % no navegador (Blob + âncora); PDF por rasterização e Storage | `:1114-1381` | 🟢 |
| CSV com `;` e BOM para o Excel pt-BR | `lib/csv.ts`; `:1364` | 🟢 |
| Cartões de resumo vindos do Dashboard, agora como filtro | `:208-211` | 🟢 |
| Deep links por parâmetros de busca | `:83-86`, `:860-873` | 🟢 |
| Excluir por função de servidor com papel conferido (e não só pela RLS) | `requisitions/api.ts:130-152` | 🟢 |
| Pendência por tabela fixa de status | `lib/requisitions.ts:129-165` | 🟢 |
| Polling de 60 s em vez de tempo real | `:892` | 🟢 |
| Motivo da recusa pelo evento mais recente entre três ações | `:1085-1112` | 🟢 |

## Estado Interno

- **Componente:** estados listados acima; nada vai para URL (além da entrada) nem para armazenamento local. O filtro não vai para o endereço, então um link não reproduz a busca. 🟢
- **Servidor:** nenhum. **Banco:** só leitura, exceto a exclusão. 🟢
- **Storage:** cada PDF exportado grava um arquivo em `requisition-pdfs` (`generateAndSaveRequisitionPdf`). 🟡

## Observabilidade

- `console.error("[logs]", err)` na carga da lista; nada no detalhe; `toast` para exclusão e PDF. 🟢
- Sem registro da exportação nem da exclusão na trilha (quem exportou o quê, quem apagou o quê). 🟢

## Riscos e Lacunas

- 🔴 Sem papel na rota e no pacote de eventos (lista de todos os tickets a qualquer logado).
- 🔴 Exclusão apaga a trilha sem registro e sem aviso; id sem codificação; sem trava de status.
- 🔴 Falhas de carga e de detalhe sem mensagem; promessa sem tratamento no detalhe.
- 🔴 Lista só dos eventos carregados × cartões de todo o `ticketMeta` × "exportar todos" que só exporta o carregado.
- 🔴 CSV sem proteção contra injeção de fórmula.
- 🟡 `maybeSingle()` em tabelas de várias linhas; corrida de respostas no painel.
- 🟡 Funções duplicadas do Monitor (`formatSla`, `formatMetricAvg`, `metricColor`) e duas descrições de evento.
- 🟡 Filtros fora da URL; "Editar" aparece sem rota de módulo e sem regra de status.
- 🟡 `exportIncludeMetadata` sem efeito.
- 🔴 `src/routes/__tests__` tem `logs.test.tsx`, `analytics.test.tsx` e outros; **não há teste de `movimentacoes`** pelo nome (conteúdo dos arquivos não aberto).
- 🔴 `ModuleDataSection` (M2, M3, M4, M6, M7), seções V3 a V5 e o diálogo de exportação lidos por amostragem.
