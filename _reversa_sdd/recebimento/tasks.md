# recebimento, Tarefas de Implementação

> Sequência executável para reimplementar a unit V5 (Recebimento) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `purchases`, `receipts` (`requisition_id` único), `requisition_items`, `audit_logs`; tipo `receipt_condition` (`ok`, `damaged`, `mismatch`)
- [ ] Papéis `admin`, `almoxarife` e `expedicao` e as funções `private.has_any_role` e `private.can_view_requisition` (unit `autenticacao-e-papeis`)
- [ ] Trigger `audit_logs_set_actor` (`public.set_audit_actor`, migração `002`) e trigger `set_updated_at`
- [ ] Clients de notificação `vpclick` (estágio `V5`) e `whatsapp` (`EXPEDICAO_RECEBIMENTO`, com `supplierName`)
- [ ] `excelTable` (`lib/excel-table`), `cn`, `AccessGuard`, `useAuth`
- [ ] Unidade anterior entregando: `compra` (requisição em `RECEBIMENTO` com linha em `purchases`)
- [ ] Componentes de UI: `Card`, `Button`, `Input`, `Select`, `Textarea`, `Badge`, `Dialog`

## Tarefas

### Banco

- [ ] T-01, Tipo `receipt_condition` e tabela `receipts`: `requisition_id` `UNIQUE` com `ON DELETE CASCADE`, `purchase_id` com `ON DELETE SET NULL`, `deliverer_name`, `carrier_company`, `condition` obrigatória, `notes`, `received_by`, `received_at` (padrão `now()`), trigger `updated_at`
  - Origem no legado: `database/001_initial_schema.sql:41-43`, `:154-166`, `:271-274`
  - Critério de pronto: segunda linha para a mesma requisição é recusada; `condition` fora do enum é recusada
  - Confiança: 🟢

- [ ] T-02, Políticas de `receipts`: `SELECT` para quem enxerga a requisição; `ALL` para `admin` e `almoxarife`; remover a política aberta `receipts_authenticated_all` da `001`
  - Origem no legado: `002:161`, `:336-347`
  - Critério de pronto: `comprador` e `cotador` não gravam recibo; o requisitante lê o próprio
  - Confiança: 🟢

- [ ] T-03, Política de `requisitions` `UPDATE` para `admin` e `almoxarife`, só em `RECEBIMENTO`
  - Origem no legado: `002:254-264`
  - Critério de pronto: almoxarife move `RECEBIMENTO` para `CONCLUÍDO` ou `COMPRA`; em outro estado, não
  - Confiança: 🟢

- [ ] T-04, Colunas `requisition_items.received_at` e `received_by` (referência a `auth.users`, `ON DELETE SET NULL`) e os comentários
  - Origem no legado: `database/024_m1_item_receipt.sql`
  - Critério de pronto: colunas existem e ficam nulas até a marcação
  - Confiança: 🟢

- [ ] T-05, Políticas de `requisition_items`: `SELECT` e `UPDATE` (hoje, qualquer autenticado)
  - Origem no legado: `007:38-45`, `:59`
  - Critério de pronto: paridade com o legado; ver T-24 para a correção
  - Confiança: 🟢

### Cliente de dados

- [ ] T-06, `getCategory` com texto acentuado (produto, viagem, serviço, manutenção, frete, locação)
  - Origem no legado: `src/features/receipts/client.ts:4-13`
  - Critério de pronto: M1 "produto", M3 "serviço", M4 "manutenção", demais códigos "locação"
  - Confiança: 🟢

- [ ] T-07, `listPendingReceiptsClient`: requisições em `RECEBIMENTO` (`updated_at` crescente) → compras → para M1, `requisition_items` de `item_type = produto` por `sort_order`; descartar requisição sem compra; `items` só com mais de um produto; `receiptId` fixo `null`; data da compra em `pt-BR` ou "—"
  - Origem no legado: `client.ts:15-83`
  - Critério de pronto: M1 com 1 item não traz `items`; requisição sem compra não aparece
  - Confiança: 🟢

- [ ] T-08, `markReceiptItemClient(itemId, received)`: lê o usuário e faz `UPDATE` de `received_at` (agora ou `null`) e `received_by` (usuário ou `null`)
  - Origem no legado: `client.ts:88-98`
  - Critério de pronto: desmarcar zera as duas colunas; falha lança o erro
  - Confiança: 🟢

- [ ] T-09, `registerReceiptClient`: validar o motivo em divergência → ler ticket e status → `upsert` em `receipts` (vazios como `null`, `received_at = agora`) → `UPDATE` da requisição (`CONCLUÍDO` com `completed_at` se `ok`; senão `COMPRA` com `completed_at` nulo) → `INSERT` `RECEIPT_REGISTERED` (falha da auditoria só gera aviso); devolver `{ condition, redirectedToPurchase }`
  - Origem no legado: `client.ts:100-159`
  - Critério de pronto: `ok` conclui; `damaged` e `mismatch` devolvem à Compra; auditoria traz `old_status`, `new_status` e `details`
  - Confiança: 🟢

### Tela

- [ ] T-10, Rota `/receipt` com `AccessGuard` (`admin`, `almoxarife`) e título "V5 Recebimento — VPRequisições"
  - Origem no legado: `src/routes/receipt.tsx:51-62`, `:235`
  - Critério de pronto: outro papel vê "Acesso restrito"
  - Confiança: 🟢

- [ ] T-11, Cabeçalho e três cartões: "Aguardando Recebimento" (contagem sem filtro), "Fluxo final" e "Tratativa" (textos fixos)
  - Origem no legado: `receipt.tsx:237-283`
  - Critério de pronto: o primeiro cartão mostra o total da fila sem aplicar busca ou filtro
  - Confiança: 🟢

- [ ] T-12, Fila: carga ao obter a sessão; busca por ticket, título ou solicitante e filtro M1 a M6 (visíveis só com a fila não vazia); estados vazios; linha com ticket, pedido, "N/M itens recebidos", fornecedor, requisitante, data, atalho para `/movimentacoes?ticket=` e botão "Receber"
  - Origem no legado: `receipt.tsx:82-85`, `:221-232`, `:285-397`
  - Critério de pronto: "Nenhum recebimento pendente." sem fila; "Nenhum resultado para os filtros atuais." com filtro sem resultado
  - Confiança: 🟢

- [ ] T-13, Diálogo: resumo (requisitante, fornecedor, NF quando existe), tabela de itens com checkbox (M1 com 2+ itens), entregador, empresa, três botões de conformidade, motivo (só em `damaged` e `mismatch`); abrir e fechar zeram tudo, e abrir copia os itens da fila
  - Origem no legado: `receipt.tsx:89-107`, `:399-551`
  - Critério de pronto: sem `items`, a tabela não aparece; reabrir o ticket mostra as marcações já gravadas
  - Confiança: 🟢

- [ ] T-14, Marcação por item com UI otimista: atualizar a lista do diálogo, gravar, replicar na fila; em erro, restaurar o item e mostrar `toast.error`; desabilitar o checkbox do item durante a gravação
  - Origem no legado: `receipt.tsx:109-143`
  - Critério de pronto: falha de gravação desfaz a marcação e mostra o erro
  - Confiança: 🟢

- [ ] T-15, Validações antes de enviar, nesta ordem: conformidade, motivo em divergência, todos os itens marcados (com singular e plural)
  - Origem no legado: `receipt.tsx:145-164`
  - Critério de pronto: "Selecione a conformidade do produto.", "Preencha o motivo da divergência antes de enviar.", "Ainda há N itens não recebidos. Marque todos antes de finalizar."
  - Confiança: 🟢

- [ ] T-16, Pós-gravação: VP Click `V5` e WhatsApp `EXPEDICAO_RECEBIMENTO` sem esperar (falha só `console.warn`), fechar o diálogo, recarregar a fila, invalidar a rota e mostrar o `toast` conforme a conformidade
  - Origem no legado: `receipt.tsx:178-204`
  - Critério de pronto: `ok` mostra "Recebimento registrado com sucesso. Fluxo concluído."; os demais, a mensagem de não conformidade e "O item foi devolvido ao fluxo de compra para tratativa."
  - Confiança: 🟢

### Notificações

- [ ] T-17, VP Click `V5`: marcar como concluída a tarefa `V4` da requisição; sem tarefa, nada
  - Origem no legado: `src/features/vpclick/server.ts:377-381`
  - Critério de pronto: a tarefa "Receber" passa a concluída
  - Confiança: 🟢

- [ ] T-18, WhatsApp `EXPEDICAO_RECEBIMENTO`: mensagem "Chegou material do pedido" à expedição (com fornecedor e solicitante) e, separada, ao requisitante, sem repetir quem já recebeu como expedição; registrar a segunda com `stage = REQUISITANTE_RECEBIDO`
  - Origem no legado: `src/features/whatsapp/server.ts:416-437`
  - Critério de pronto: requisitante que também é da expedição recebe só uma mensagem
  - Confiança: 🟢

### Testes

- [ ] T-19, Testes de `getCategory` e de `listPendingReceiptsClient` com `supabaseBrowser` simulado: ordem, descarte sem compra, `items` só com 2+, `receiptId` nulo
  - Origem no legado: não existe (lacuna 16)
  - Critério de pronto: cada ramo da T-07 verificado
  - Confiança: 🔴

- [ ] T-20, Testes de `markReceiptItemClient` e `registerReceiptClient`: destino por conformidade, `completed_at`, campos vazios como `null`, motivo obrigatório, auditoria e sua falha sem lançar
  - Origem no legado: não existe
  - Critério de pronto: cada ramo das T-08 e T-09 verificado
  - Confiança: 🔴

- [ ] T-21, Testes da rota `/receipt` com Testing Library: validações (T-15), marcação otimista e reversão (T-14), filtros, mensagens de resultado (T-16)
  - Origem no legado: não existe
  - Critério de pronto: os cenários Gherkin do `requirements.md` passam
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-22 **(correção)**, Tornar a gravação atômica: função SQL (`SECURITY INVOKER`, como `decide_approval_items`) que valide o estado, grave `receipts`, mude a requisição e registre a auditoria numa transação, conferindo as linhas afetadas
  - Origem no legado: risco do `design.md` (três escritas sem transação)
  - Critério de pronto: falha em qualquer passo desfaz os anteriores; `UPDATE` bloqueado por RLS vira erro
  - Confiança: 🔴

- [ ] T-23 **(correção)**, Restringir ou remover as server functions `registerReceipt` e `listPendingReceipts` (sem chamador, service role, sem sessão), ou exigir sessão e papel
  - Origem no legado: `api.ts:108-224`
  - Critério de pronto: chamada sem papel de `almoxarife` ou `admin` é recusada
  - Confiança: 🔴

- [ ] T-24 **(correção)**, Limitar o `UPDATE` das colunas de recebimento de `requisition_items` a `admin` e `almoxarife` (função ou política por coluna)
  - Origem no legado: `007:44-45` (lacuna 10)
  - Critério de pronto: usuário de outro papel não consegue marcar item como recebido
  - Confiança: 🔴

- [ ] T-25 **(correção)**, Definir o destino das marcações por item numa devolução à Compra (zerar `received_at` e `received_by`, ou manter) e enviar `received_by` com o usuário atual na regravação (o padrão da coluna só vale no `INSERT`)
  - Origem no legado: RN-16, RN-21 (lacunas 3 e 8)
  - Critério de pronto: ao voltar a `RECEBIMENTO`, o estado dos itens segue a regra decidida; o recibo traz o responsável
  - Confiança: 🔴

- [ ] T-26 **(correção)**, Variar o aviso e a tarefa do VP Click pela conformidade: não anunciar chegada nem concluir "Receber" quando o material foi devolvido à Compra
  - Origem no legado: RN-25 a RN-28 (lacunas 1 e 2)
  - Critério de pronto: em `damaged` e `mismatch`, a mensagem diz que houve divergência (ou não é enviada), e a tarefa segue a regra decidida
  - Confiança: 🔴

- [ ] T-27 **(correção)**, Aplicar `trim` ao motivo e às observações na gravação, limpar `notes` ao mudar para "Em ordem", tratar a falha da recarga fora do `try` da gravação e traduzir erros do Postgres como em V4
  - Origem no legado: `client.ts:108`, `:125`, `receipt.tsx:195-211`, `:527` (lacunas 12 e 15)
  - Critério de pronto: motivo " avaria " grava "avaria"; erro de recarga não mostra falha do recebimento; erro de permissão mostra mensagem legível
  - Confiança: 🟡

- [ ] T-28 **(melhoria)**, Guardar cada ocorrência de recebimento (sem sobrescrever) e a lista de itens e a hora de cada marcação na auditoria
  - Origem no legado: RN-20 (lacuna 7), observabilidade do `design.md`
  - Critério de pronto: duas passagens por `RECEBIMENTO` deixam dois registros distinguíveis
  - Confiança: 🔴

- [ ] T-29 **(melhoria)**, Quantidade recebida por item, desfecho parcial (devolver só os itens avariados) e anexo ou foto da avaria
  - Origem no legado: RN-10 a RN-12 (lacunas 4, 5 e 14)
  - Critério de pronto: um item avariado não impede registrar os demais; a quantidade conferida é comparada com a comprada
  - Confiança: 🔴

- [ ] T-30 **(melhoria)**, Deep-link `?req=` em `/receipt` (o VP Click aponta para a rota sem parâmetro) e paginação da fila
  - Origem no legado: `vpclick/server.ts:369`, `receipt.tsx:51-62`
  - Critério de pronto: o link da tarefa abre direto o diálogo do ticket
  - Confiança: 🟡

## Ordem sugerida

1. Banco: T-01 a T-05.
2. Cliente de dados: T-06 a T-09.
3. Tela: T-10 a T-16.
4. Notificações: T-17 e T-18.
5. Testes: T-19 a T-21.
6. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-22 a T-30.

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1, 2: aviso e tarefa do VP Click em não conformidade | T-16, T-17, T-18, T-26 |
| 3, 8: marcações após devolução; `received_by` | T-25 |
| 4, 5, 14: desfecho parcial, quantidade, evidência | T-29 |
| 6: política para M2 a M6 | T-07 |
| 7: recibo sobrescrito | T-28 |
| 9: sem transação | T-22 |
| 10, 11: `requisition_items` aberta; comprador em `RECEBIMENTO` | T-03, T-05, T-24 |
| 12, 15: erro cru e `notes` residual | T-27 |
| 13: server functions sem sessão | T-23 |

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token e papel (`almoxarife`, `admin`) em `listPendingReceipts` e `registerReceipt`.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-02 **(correção, P6)** — Guardar histórico de recibos por requisição e zerar `received_at`/`received_by` dos itens ao devolver a requisição à compra.
  - Origem: decisão do usuário em `questions.md` (P6); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-03 **(correção, P11)** — Variar a mensagem de `EXPEDICAO_RECEBIMENTO` pela conformidade e enviar WhatsApp aos almoxarifes quando a requisição entra em `RECEBIMENTO` (hoje só há a tarefa no VP Click).
  - Origem: decisão do usuário em `questions.md` (P11); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
