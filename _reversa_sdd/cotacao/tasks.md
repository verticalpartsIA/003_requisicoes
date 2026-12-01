# cotacao, Tarefas de Implementação

> Sequência executável para reimplementar a unit V2 (Cotação) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `audit_logs`, `approvals` (com `requisition_id` único), `settings` e o enum de status da requisição (ver `_reversa_sdd/erd-complete.md`)
- [ ] Papéis `admin`, `comprador`, `cotador`, `aprovador` e as funções `private.has_role` e `private.has_any_role` (unit `autenticacao-e-papeis`)
- [ ] `AccessGuard`, `useAuth` e `friendlySupabaseError`
- [ ] `getApprovalLevelForValue` e `getTierThresholds` (unit `administracao`)
- [ ] `parseBRLNumber`
- [ ] `getM5SummaryItems` (unit `requisicoes-m5-frete`, T-31)
- [ ] Clients de notificação `vpclick` (estágio `V2`) e `whatsapp` (`APROVACAO_PENDENTE`, `REQUISITANTE_DEVOLVIDO_INFO`)
- [ ] Componentes de UI: `Card`, `Badge`, `Button`, `Input`, `Label`, `Textarea`, `Select`, `Dialog`

## Tarefas

### Banco e políticas

- [ ] T-01, Criar `quotations` (uma por requisição, `UNIQUE requisition_id`, `win_criteria`, `status`, `winner_supplier_id`, `started_at`, `completed_at`, trigger de `updated_at`) e o enum `quotation_status` (`pending`, `quoting`, `awaiting_proposals`, `selecting_winner`, `completed`)
  - Origem no legado: `database/001_initial_schema.sql:97-108`
  - Critério de pronto: segunda cotação para a mesma requisição é recusada pelo banco
  - Confiança: 🟢

- [ ] T-02, Criar `quotation_suppliers` (`price numeric(12,2)`, `deadline date`, `proposal_received`, `is_winner`, `item_id`) **sem** unicidade em `(quotation_id, item_id)`
  - Origem no legado: `001:110-121`, `007`, `011` e `029` (a unicidade foi criada e removida)
  - Critério de pronto: várias propostas do mesmo item e da mesma cotação são aceitas
  - Confiança: 🟢

- [ ] T-03, Criar `requisition_items` (`item_type` `voo`/`hotel`/`carro`/`produto`, `status` `pending`/`quoted`/`approved`/`rejected`/`purchased`, `product_code`, `quantity`) e `approval_items` (`UNIQUE (approval_id, item_id)`)
  - Origem no legado: `database/007_travel_items.sql`, `023_m1_item_quotation.sql`
  - Critério de pronto: `upsert onConflict approval_id,item_id` funciona; só itens `pending` podem ser apagados
  - Confiança: 🟢

- [ ] T-04, Políticas de acesso: `quotations` e `quotation_suppliers` para `admin`, `comprador`, `cotador`; `approvals` `INSERT` para os mesmos três; `requisitions` `UPDATE` para `cotador` em `ABERTO`/`COTAÇÃO` e para `admin`/`comprador` em `ABERTO`/`COTAÇÃO`/`COMPRA`/`RECEBIMENTO`
  - Origem no legado: `database/002_auth_roles_rls.sql`, `033_cotador_role_rls.sql`
  - Critério de pronto: usuário sem papel não lê nem escreve cotações
  - Confiança: 🟢

- [ ] T-05, Reabertura de aprovação: política `approvals_reopen_comprador` (de `approved` para `pending`, só `admin` e `comprador`) e trigger `enforce_approvals_reopen_transition`
  - Origem no legado: `database/025_reopen_quotation_correction.sql`
  - Critério de pronto: alterar valor, nível ou decisão de uma aprovação decidida sem voltar a `pending` falha
  - Confiança: 🟢

### Rota, fila e filtros

- [ ] T-06, Criar a rota `/quoting` com `AccessGuard` (`admin`, `comprador`, `cotador`), título "V2 Cotação — VPRequisições" e carga da fila e da lista de correção quando há sessão
  - Origem no legado: `src/routes/quoting.tsx:96-104`, `:204-208`, `:789`
  - Critério de pronto: usuário sem papel vê "Acesso restrito"
  - Confiança: 🟢

- [ ] T-07, `listQuotationQueueClient`: requisições `ABERTO` e `COTAÇÃO` (mais antigas primeiro), cotações, fornecedores e itens; status derivado (`mapQuotationStatus`); `winCriteria` padrão `price`
  - Origem no legado: `src/features/quotations/client.ts:17-264`
  - Critério de pronto: RN-01 a RN-03
  - Confiança: 🟢

- [ ] T-08, **Separar a leitura da fila da sincronização de itens** (melhoria): mover a criação de itens de M2 e de M1 e a remoção de itens M1 pendentes para o momento em que o `module_data` muda (criação ou edição da requisição) ou para uma função no banco
  - Origem no legado: `client.ts:93-170` (RN-08; Lacuna 5)
  - Critério de pronto: listar a fila não grava nada; dois usuários abrindo a tela ao mesmo tempo não duplicam itens
  - Confiança: 🟡 (depende de decisão)

- [ ] T-09, **Chave estável do item M1** (melhoria): gravar no `module_data` (ou em `requisition_items`) um identificador por item em vez de `código::descrição`
  - Origem no legado: `client.ts:120-135` (RN-09)
  - Critério de pronto: dois itens com mesmo código e descrição não se confundem na sincronização
  - Confiança: 🟡

- [ ] T-10, Cartões de contagem por status, busca por ticket e título, filtros de módulo (M1 a M6) e urgência, atalho para `/movimentacoes?ticket=`, botões "Cotar"/"Continuar" e "Devolver"
  - Origem no legado: `quoting.tsx:771-786`, `:801-912`
  - Critério de pronto: RN-04 a RN-06; mensagens de fila vazia idênticas
  - Confiança: 🟢

- [ ] T-11, **Contar também o status `quoting`** nos cartões (correção)
  - Origem no legado: `quoting.tsx:771-776` (RN-04)
  - Critério de pronto: soma dos cartões igual ao tamanho da fila
  - Confiança: 🟡

- [ ] T-12, Exibir ao cotador o título, as "Observações do Requisitante" e, em M5, o resumo de serviços e equipamentos
  - Origem no legado: `quoting.tsx:962-996`
  - Critério de pronto: RN-49
  - Confiança: 🟢

- [ ] T-13, **Mostrar ao cotador os dados do pedido de M2, M3, M4 e M6** (melhoria): um resumo por módulo (viagem: datas, origem, destino, passageiro; serviço; manutenção; locação: categorias, período, ART, local), no padrão de `getM5SummaryItems`
  - Origem no legado: ausência (RN-49, RN-50; Lacuna 8), `src/lib/m5-freight-summary.ts` como modelo
  - Critério de pronto: o cotador cota sem abrir outra tela; cada campo novo tem teste
  - Confiança: 🟡 (depende de decisão)

### Modo padrão

- [ ] T-14, `ensureQuotation`: criar ou reaproveitar a cotação da requisição; `started_at` só quando estava `pending`; `INSERT` seguido de `SELECT` separado
  - Origem no legado: `client.ts:266-303`
  - Critério de pronto: chamar duas vezes não cria duas cotações
  - Confiança: 🟢

- [ ] T-15, `syncSuppliers`: apagar os fornecedores ausentes, `upsert` dos demais (`id` só quando já existe), `is_winner=false`, preço por `parseBRLNumber`
  - Origem no legado: `client.ts:305-353`
  - Critério de pronto: RN-13
  - Confiança: 🟢

- [ ] T-16, Fase 1 (Fornecedores): de 1 a 3, nome obrigatório, adicionar e remover; `advanceToProposals` chama `saveQuotationSuppliersClient` (cotação `awaiting_proposals`, requisição `COTAÇÃO`, `QUOTATION_STARTED`) com compensação para `pending` em caso de falha
  - Origem no legado: `quoting.tsx:351-369`, `:432-462`, `:1013-1065`; `client.ts:355-405`
  - Critério de pronto: RN-11 a RN-14
  - Confiança: 🟢

- [ ] T-17, **Gravar `QUOTATION_STARTED` uma única vez e com o status real** (correção): só quando a requisição ainda está `ABERTO`; `old_status` lido da requisição
  - Origem no legado: `client.ts:382-390` (RN-12; Lacuna 6)
  - Critério de pronto: avançar a fase 1 de novo não repete o evento; o evento nunca diz `ABERTO → COTAÇÃO` para uma requisição que já estava em `COTAÇÃO`
  - Confiança: 🟡

- [ ] T-18, Fase 2 (Propostas): "Proposta recebida" libera preço, prazo e observações; `saveQuotationProposalsClient` grava e passa a `selecting_winner`; com um fornecedor só, ele já vem selecionado
  - Origem no legado: `quoting.tsx:370-372`, `:464-498`, `:1067-1139`; `client.ts:407-431`
  - Critério de pronto: RN-15 e RN-17
  - Confiança: 🟢

- [ ] T-19, **Validar o preço na fase 2** (correção): exigir número maior que zero, mostrar erro de campo e não aceitar texto que `parseBRLNumber` rejeita
  - Origem no legado: `quoting.tsx:370`, `client.ts:329` (RN-16; Lacuna 7)
  - Critério de pronto: "abc" e "0" não habilitam "Selecionar Vencedor"
  - Confiança: 🟡 (depende de decisão)

- [ ] T-20, Fase 3 (Vencedor): critério (Menor Preço, Melhor Prazo, Preço + Prazo), clique no fornecedor e confirmação "Confirmar e Enviar ao V3"
  - Origem no legado: `quoting.tsx:136-140`, `:1141-1273`
  - Critério de pronto: RN-18 e RN-19
  - Confiança: 🟢

- [ ] T-21, `finalizeQuotationClient`: validar vencedor com preço, calcular a alçada, zerar e marcar vencedor, concluir a cotação, requisição `APROVAÇÃO`, `approvals` por `upsert onConflict requisition_id` (`decision=pending`), `WINNER_SELECTED` e `APPROVAL_REQUESTED`
  - Origem no legado: `client.ts:464-567`
  - Critério de pronto: RN-20 a RN-23; re-finalizar troca o vencedor sem violar a unicidade
  - Confiança: 🟢

- [ ] T-22, **Aplicar ou remover o critério de vitória** (decisão de produto): ou o critério passa a ordenar ou sugerir o vencedor e é gravado também em M2 e na fracionada, ou o campo sai da tela
  - Origem no legado: `quoting.tsx:661-691`, `client.ts:499-501` (RN-18, RN-33; Lacuna 1)
  - Critério de pronto: `win_criteria` reflete a escolha em todos os três modos, ou o campo some
  - Confiança: 🟡 (depende de decisão)

### Viagem (M2)

- [ ] T-23, Diálogo de viagem: um bloco por item (`voo`, `hotel`, `carro`) com fornecedor, valor, data e observações, total estimado ao vivo; "Nenhum item encontrado" e botão desabilitado quando não há itens
  - Origem no legado: `quoting.tsx:269-289`, `:1547-1650`
  - Critério de pronto: RN-25 e RN-28
  - Confiança: 🟢

- [ ] T-24, `handleM2Submit` e `saveItemQuotes`: validar fornecedor e valor maior que zero em todos os itens; um `quotation_suppliers` vencedor por item (`id` sempre presente no lote), total, alçada, `approvals`, `approval_items`, itens `quoted`, requisição `APROVAÇÃO`, `M2_QUOTE_COMPLETED`
  - Origem no legado: `quoting.tsx:556-616`, `client.ts:833-962`
  - Critério de pronto: RN-25 a RN-27
  - Confiança: 🟢

- [ ] T-25, **Tratar a falha ao marcar os itens `quoted` como erro** (correção): hoje só `console.warn`, e a requisição segue a `APROVAÇÃO` com itens `pending`
  - Origem no legado: `client.ts:927-928`, `:1079-1080` (RN-29)
  - Critério de pronto: falha ao atualizar os itens interrompe a finalização ou é registrada de forma visível
  - Confiança: 🟡

### Fracionada (M1 com 2+ itens)

- [ ] T-26, Fase 1: até 3 nomes (o primeiro obrigatório), bloqueio de nomes repetidos ignorando maiúsculas e espaços; reabrir reconstrói os nomes a partir das propostas gravadas (no máximo 3)
  - Origem no legado: `quoting.tsx:291-341`, `:620-632`, `:1322-1360`
  - Critério de pronto: RN-30 e RN-38
  - Confiança: 🟢

- [ ] T-27, Fase 2: valor unitário e prazo por fornecedor e item; avançar exige ao menos uma proposta com valor maior que zero em **cada** item
  - Origem no legado: `quoting.tsx:634-655`, `:1362-1433`
  - Critério de pronto: RN-31
  - Confiança: 🟢

- [ ] T-28, Fase 3: vencedor por item por clique ou "Selecionar automaticamente" (menor valor, menor prazo, preço + prazo/1e13); revalidar o vencedor contra o estado atual das propostas; total estimado só dos vencedores
  - Origem no legado: `quoting.tsx:657-704`, `:1435-1545`
  - Critério de pronto: RN-32
  - Confiança: 🟢

- [ ] T-29, `handleM1BidsSubmit` e `saveM1ItemBidsClient`: preço da proposta = unitário × quantidade; apagar propostas ausentes; `upsert` de todas; exigir ao menos um vencedor; total e alçada só dos vencedores; `approvals`; `approval_items` só dos vencedores; itens vencedores `quoted`; requisição `APROVAÇÃO`; `M1_ITEMS_QUOTE_COMPLETED`
  - Origem no legado: `quoting.tsx:706-769`, `client.ts:984-1114`
  - Critério de pronto: RN-34 a RN-37
  - Confiança: 🟢

- [ ] T-30, **Evitar a perda de precisão na ida e volta do preço** (melhoria): guardar também o valor unitário (ou a quantidade usada) em `quotation_suppliers` em vez de dividir ao reabrir
  - Origem no legado: `quoting.tsx:311-321`, `:733` (RN-34)
  - Critério de pronto: reabrir uma cotação mostra o mesmo valor unitário que foi digitado
  - Confiança: 🟡

- [ ] T-31, **Guardar o progresso da fracionada entre as fases** (melhoria): gravar fornecedores e propostas ao avançar, como no modo padrão
  - Origem no legado: `quoting.tsx:383-391`, `client.ts:984-1114` (só grava ao final)
  - Critério de pronto: fechar o diálogo na fase 2 não perde os preços digitados
  - Confiança: 🟡 (depende de decisão)

### Devolução e correção

- [ ] T-32, Devolver ao solicitante: diálogo com motivo obrigatório; `returnQuotationForInfoClient` grava `QUOTATION_RETURNED_FOR_INFO` **antes** e propaga falha, depois põe `REJEITADO`; WhatsApp `REQUISITANTE_DEVOLVIDO_INFO` com o motivo
  - Origem no legado: `quoting.tsx:393-430`, `:1654-1688`; `client.ts:441-462`
  - Critério de pronto: RN-39 e RN-40; sem marcador, a requisição não muda de status
  - Confiança: 🟢

- [ ] T-33, Lista "Cotações Aprovadas — Corrigir Preço": requisições em `COMPRA` com aprovação `approved` e seus vencedores (com descrição do item quando há)
  - Origem no legado: `client.ts:611-683`, `quoting.tsx:911-957`
  - Critério de pronto: RN-42
  - Confiança: 🟢

- [ ] T-34, `correctQuotationPriceClient`: validações (motivo, ao menos uma correção, preços finitos e maiores que zero, requisição em `COMPRA`, aprovação `approved`, "Nenhum preço foi alterado"); novo total somando **todos** os vencedores; atualizar preços, `approval_items` e `requisition_items`; zerar a aprovação; requisição `APROVAÇÃO`; `QUOTATION_PRICE_CORRECTED` e `APPROVAL_REQUESTED` (`reopened`); WhatsApp `APROVACAO_PENDENTE`; não mexer em `purchases`
  - Origem no legado: `client.ts:691-831`, `quoting.tsx:210-267`, `:1690-1759`
  - Critério de pronto: RN-41 a RN-46
  - Confiança: 🟢

- [ ] T-35, **Conferir o resultado de cada `UPDATE` da correção e da finalização** (correção): se uma escrita bloqueada por RLS afetar zero linhas, interromper e avisar; esconder "Corrigir preço" de quem não pode reabrir a aprovação (só `admin` e `comprador`)
  - Origem no legado: `client.ts:751-798`, `quoting.tsx:789`, `database/025` e `033` (Lacuna 3)
  - Critério de pronto: um `cotador` não vê o botão, e uma escrita bloqueada nunca deixa preços novos com aprovação antiga
  - Confiança: 🟡 (correção proposta; falha original não executada)

- [ ] T-36, **Somar `approval_items` e `approvals.total_value` de uma só fonte na correção** (correção): atualizar `approval_items` de todos os vencedores, não só dos alterados, e conferir que a soma bate com o total
  - Origem no legado: `client.ts:735-780` (risco do `design.md`)
  - Critério de pronto: depois da correção, `approvals.total_value` é igual à soma de `approval_items.price`
  - Confiança: 🟡

### Atomicidade, segurança e dívida

- [ ] T-37, **Mover finalizar, correção e devolução para funções no banco** (correção, uma transação por operação): `finalize_quotation`, `finalize_item_quotation` (M2 e fracionada), `correct_quotation_price`, `return_quotation_for_info`, cada uma com a auditoria dentro
  - Origem no legado: `client.ts:464-567`, `:833-962`, `:984-1114`, `:691-831` (Lacuna 4); modelo em `database/031_decide_approval_items_atomic.sql`
  - Critério de pronto: falha em qualquer passo desfaz tudo; nunca existe requisição em `APROVAÇÃO` sem aprovação
  - Confiança: 🟡 (depende de decisão)

- [ ] T-38, **Remover ou proteger as server functions de cotação** (correção de segurança): apagar `finalizeQuotation`, `saveQuotationSuppliers`, `saveQuotationProposals`, `returnQuotationForInfo`, `listQuotationQueue` e as importações mortas em `quoting.tsx`, ou exigir sessão e papel com token
  - Origem no legado: `api.ts:302-535`, `quoting.tsx:46-53` (Lacuna 2)
  - Critério de pronto: nenhuma server function de cotação escreve sem sessão e papel; `typecheck` e `lint` passam sem as importações
  - Confiança: 🟡 (depende de decisão)

- [ ] T-39, **Uma única regra de alçada e de limites** (melhoria): ler os limites por um único caminho, tratando `NaN`, e usar o mesmo em cliente e servidor
  - Origem no legado: `admin/api.ts:90-103`, `api.ts:142-159`, `approval.ts` (RN-21; Lacuna 10)
  - Critério de pronto: `tier1_max` ou `tier2_max` não numérico cai no padrão nos dois lados
  - Confiança: 🟡

- [ ] T-40, **Unificar o preço digitado** (melhoria): um só entendimento de ponto e vírgula nos campos de preço (modo padrão com texto e as outras telas com `type="number"`), e mensagem de erro ao rejeitar
  - Origem no legado: `number.ts:15-34`, `quoting.tsx:1396`, `:1587`, `:1099` (risco do `design.md`)
  - Critério de pronto: `"1.500"` e `"1.5"` significam o mesmo em todas as telas
  - Confiança: 🟡

- [ ] T-41, Notificações ao finalizar: VP Click `V2` e WhatsApp `APROVACAO_PENDENTE` com o total, ambas `.catch(console.warn)`; **enviar o nome do solicitante** e o valor numérico já validado em vez de reler o texto (melhoria)
  - Origem no legado: `quoting.tsx:520-537`, `:589-607`, `:741-760` (RN-47, RN-48; Lacuna 13)
  - Critério de pronto: falha de notificação não desfaz; o aviso nunca sai com valor 0 por texto inválido
  - Confiança: 🟢 (original) / 🟡 (melhorias)

- [ ] T-42, **Exigir mais de uma proposta acima de um valor** e **exigir `proposal_received` do vencedor** (decisão de produto)
  - Origem no legado: `client.ts:476-479`, `api.ts:457-461` (Lacunas 11 e 12)
  - Critério de pronto: regra registrada e validada tanto na tela quanto no banco
  - Confiança: 🟡 (depende de decisão)

## Tarefas de Teste

> Não há teste de cotação no legado; `workflows.test.tsx` só confere a lista de status. Todas as tarefas abaixo são novas.

- [ ] TT-01, `mapQuotationStatus`: cotação existente prevalece; `ABERTO` → `pending`; `COTAÇÃO` → `quoting`; outro → `completed`
- [ ] TT-02, `getApprovalLevelForValue` com os limites 1500 e 3500: 1500 → 1, 1500,01 → 2, 3500 → 2, 3500,01 → 3; e com limite não numérico (T-39)
- [ ] TT-03, `listQuotationQueueClient`: M2 cria `voo`, `hotel` e `carro` conforme `needs_hotel` e `needs_local_car`; M1 com 1 item não é fracionado; M1 com 2 itens espelha `module_data.items`; item pendente removido é apagado e item cotado permanece
- [ ] TT-04, `syncSuppliers`: apaga os ausentes, mantém `id`, `is_winner=false`, preço "1.234,56" → 1234.56
- [ ] TT-05, `saveQuotationSuppliersClient`: cotação `awaiting_proposals`, requisição `COTAÇÃO`, `QUOTATION_STARTED`; falha na sincronização volta a cotação a `pending`; repetição não duplica o evento (depende de T-17)
- [ ] TT-06, `finalizeQuotationClient`: vencedor com preço 2000 → aprovação nível 2 e `total_value=2000`; vencedor sem preço → erro; re-finalizar com outro vencedor não viola a unicidade; `WINNER_SELECTED` e `APPROVAL_REQUESTED` gravados
- [ ] TT-07, `saveM2QuoteClient`: total e alçada pela soma; `approval_items` por item; itens `quoted`; `M2_QUOTE_COMPLETED`
- [ ] TT-08, `saveM1ItemBidsClient`: sem vencedor → erro; total só dos vencedores; `approval_items` só dos vencedores; propostas ausentes apagadas
- [ ] TT-09, Fracionada na tela: nomes repetidos bloqueiam; item sem proposta bloqueia a fase 3; vencedor que perdeu o preço é recusado; "Selecionar automaticamente" por preço, prazo e preço + prazo; preço gravado = unitário × quantidade e dividido ao reabrir
- [ ] TT-10, Modo padrão na tela: botões desabilitados sem nome ou sem proposta; com um fornecedor só, vem selecionado; "Voltar" não grava
- [ ] TT-11, Devolver: sem motivo o botão fica desabilitado; auditoria antes do status; falha na auditoria não muda o status
- [ ] TT-12, Correção: fora de `COMPRA` e sem aprovação `approved` → erro; nenhum preço alterado → erro; total soma todos os vencedores; aprovação volta a `pending` e a requisição a `APROVAÇÃO`; compra não é tocada
- [ ] TT-13, Correção por `cotador`: esconde o botão ou falha com mensagem (depende de T-35)
- [ ] TT-14, Contadores: soma dos cartões igual à fila (depende de T-11)
- [ ] TT-15, Políticas: usuário sem papel não lê nem escreve `quotations`; reabrir aprovação só `admin` e `comprador`; trigger recusa mudar valor sem voltar a `pending`
- [ ] TT-16, `AccessGuard` em `/quoting` para `admin`, `comprador`, `cotador` e para outro papel
- [ ] TT-17, Funções no banco (T-37): atomicidade (falha no meio desfaz tudo)
- [ ] TT-18, Server functions (T-38): chamada sem sessão é recusada, ou a rota não existe

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Procurar requisições em `APROVAÇÃO` sem linha em `approvals`, e cotações `completed` sem aprovação (consequência de falha sem transação)
  - Origem no legado: `client.ts:464-567`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-02, Procurar aprovações com `approvals.total_value` diferente da soma de `approval_items.price` (consequência de RN-43 e do risco do `design.md`)
  - Origem no legado: `client.ts:735-780`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-03, Procurar preços corrigidos por `cotador` com aprovação ainda `approved` ou requisição ainda em `COMPRA` (correção parcial por RLS)
  - Origem no legado: `client.ts:751-798`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-04, Procurar `requisition_items` duplicados (mesmo `requisition_id`, `item_type` e `description`) criados pela leitura da fila
  - Origem no legado: `client.ts:93-170`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-05, Listar cotações `completed` com `win_criteria` nulo (todas as de M2 e as fracionadas) antes de qualquer relatório que o use
  - Origem no legado: `client.ts:499-501`, `:839`, `:984`
  - Confiança: 🟡
- [ ] TM-06, Listar `audit_logs` `QUOTATION_STARTED` repetidos por requisição (T-17)
  - Origem no legado: `client.ts:382-390`
  - Confiança: 🟡
- [ ] TM-07, Conferir `settings` com `tier1_max` ou `tier2_max` não numéricos
  - Origem no legado: `admin/api.ts:90-103`
  - Confiança: 🔴 (consulta não executada)

## Ordem Sugerida

1. T-01 a T-05: banco e políticas.
2. T-06, T-07, T-10, T-12, T-14 e T-15: rota, fila, filtros e utilitários.
3. T-16, T-18, T-20 e T-21: modo padrão de ponta a ponta (cobre M3 a M6 e M1 de um item).
4. T-23 e T-24: viagem (M2).
5. T-26 a T-29: fracionada (M1 com 2+ itens).
6. T-32 a T-34: devolução e correção.
7. T-41: notificações.
8. Segurança e atomicidade, logo depois do caminho mínimo: T-38, T-35 e T-37.
9. Por último, por dependerem de decisão: T-08, T-09, T-11, T-13, T-17, T-19, T-22, T-25, T-30, T-31, T-36, T-39, T-40 e T-42.

Bloqueios: T-04 e T-05 dependem de `autenticacao-e-papeis`. T-12 depende de `requisicoes-m5-frete` (T-31). T-21, T-24, T-29 e T-34 dependem de `aprovacao` e `compra` para o consumo do resultado. T-32 depende de `requisicoes-m1-produtos` (reenvio restaura `ABERTO`) e de `movimentacoes`. T-41 depende de `vpclick` e `whatsapp-sla-links-rapidos`. T-39 depende de `administracao`.

## Lacunas Pendentes (🔴)

1. **Critério de vitória (T-22):** é só um rótulo? Aplicar, gravar ou remover?
2. **Server functions sem sessão (T-38):** remover ou proteger?
3. **Cotador e a correção (T-35):** confirmar em produção que a correção fica pela metade.
4. **Atomicidade (T-37):** mover para o banco?
5. **Leitura que escreve (T-08):** mover a sincronização de itens?
6. **`QUOTATION_STARTED` repetido (T-17).**
7. **Preço zero ou texto inválido (T-19).**
8. **Resumo para o cotador (T-13):** M2, M3, M4 e M6.
9. **Três modos duplicados:** extrair um núcleo comum de "gravar propostas, calcular alçada, criar aprovação, mover a requisição".
10. **Limites de alçada (T-39):** um só caminho e tratamento de `NaN`.
11. **Mínimo de propostas por valor (T-42).**
12. **Vencedor sem proposta marcada (T-42).**
13. **`requesterName` vazio (T-41).**
14. **M7 na fila:** confirmar que não passa por aqui (ver `quadro-comando-m7`, Lacuna 8).
15. **Testes:** a unit não tem nenhum.
16. **Cobertura:** falta ler `lib/m5-freight-summary.ts` por inteiro, o ator em `audit_logs`, as telas de Aprovação e Compra que consomem o resultado e `database/029` por inteiro.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token e papel (`comprador`, `cotador`, `admin`) em todas as funções de servidor de cotação, e passar o token do navegador (`accessToken`) nas chamadas.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-02 **(correção, P7)** — Aplicar o critério de vitória à escolha do vencedor (menor preço, melhor prazo, preço + prazo) e gravá-lo na cotação fracionada (`saveM1ItemBidsClient`).
  - Origem: decisão do usuário em `questions.md` (P7); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
