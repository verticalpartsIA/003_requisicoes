# movimentacoes, Tarefas de Implementação

> Sequência executável para reimplementar a unit Movimentações (`/movimentacoes`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Unit `auditoria-e-logs` pronta: `getLogsOverview` com `entries`, `ticketMeta`, `totalEntries`; `ACTION_INFO`. 🟢
- [ ] Tabelas `requisitions` (com `edition`, `module_data`), `quotations` + `quotation_suppliers`, `approvals`, `purchases`, `receipts`, `audit_logs`, com RLS de leitura para o usuário. 🟢
- [ ] Baldes de Storage `travel-docs` (anexos) e `requisition-pdfs` (PDF). 🟢
- [ ] `lib/requisitions` (`pendencyOf`, `MODULE_ROUTES`, `OPEN_STATUSES`), `lib/csv` (`csvRow`), `lib/excel-table`, `lib/auth-token-client`, `useAuth` com `hasRole`. 🟢
- [ ] `deleteRequisition` (admin, servidor) e `generateAndSaveRequisitionPdf` disponíveis. 🟢
- [ ] Telas de módulo aceitando `?edit=` e `?duplicate=`. 🟡 (`products.tsx` valida `edit`; `duplicate` e os demais módulos não conferidos)

## Tarefas

### Rota e carga

- [ ] T-01, Criar a rota `/movimentacoes` com `validateSearch` (`ticket`, `module` como texto opcional) e título "Movimentações — VPRequisições".
  - Origem no legado: `src/routes/movimentacoes.tsx:82-97`
  - Critério de pronto: parâmetro não texto vira `undefined`.
  - Confiança: 🟢

- [ ] T-02, Aplicar os deep links: `ticket` preenche a busca e abre o painel; `module` define o filtro de módulo.
  - Origem: `:860-873`
  - Critério de pronto: `?ticket=M1-000105` abre o painel; `?module=M3` filtra.
  - Confiança: 🟢

- [ ] T-03, Carregar o pacote de eventos ao entrar e a cada 60 s em silêncio, refazendo quando `entriesLimit` muda; cancelar ao sair.
  - Origem: `:875-897`
  - Critério de pronto: sem sessão não chama; limpa o intervalo ao sair.
  - Confiança: 🟢

- [ ] T-04, Botão "Carregar mais eventos (N de M)" que soma 200 ao limite.
  - Origem: `:1742-1753`
  - Critério de pronto: aparece só quando `totalEntries` é maior que o carregado.
  - Confiança: 🟢

### Lista e filtros

- [ ] T-05, Implementar os filtros de módulo, etapa e SLA (sobre o evento) e a busca (ticket, descrição, ator, departamento, ação, solicitante, título).
  - Origem: `:204-206`, `:1389-1407`
  - Critério de pronto: o ticket aparece se algum evento passar; busca sem diferenciar caixa.
  - Confiança: 🟢

- [ ] T-06, Agrupar por ticket (ordem do evento mais recente) e aplicar o status rápido sobre `ticketMeta` (`matchesQuickFilter`).
  - Origem: `:211-239`, `:1410-1418`
  - Critério de pronto: `OPEN` cobre os seis status de `OPEN_STATUSES`.
  - Confiança: 🟢

- [ ] T-07, Quatro cartões de resumo (Abertos, Em Cotação, Em Aprovação, Concluídos) com contagem sobre todo o `ticketMeta`; clique filtra a lista.
  - Origem: `:213-234`, `:1423-1435`, `:1458-1495`
  - Critério de pronto: contagens vêm de `ticketMeta`; clique aplica o filtro.
  - Confiança: 🟡 (tratamento do clique não lido)

- [ ] T-08, Linha de ticket: módulo (rótulo), "N ações", pior SLA, título e solicitante, pendência (`pendencyOf` com cor por tom), último evento e data; expansão com linha do tempo cronológica (etapa, descrição, selo de SLA, ator com papel, departamento, data, "Tempo na etapa").
  - Origem: `:1573-1737`, `:99-198`
  - Critério de pronto: ponto colorido por SLA do evento; selo "SLA Excedido / Atenção / No prazo".
  - Confiança: 🟢

### Painel de detalhe

- [ ] T-09, Ao selecionar um ticket, ler `requisitions` por `ticket_number` e, por `requisition_id`, `quotations` (com fornecedores), `approvals`, `purchases`, `receipts` e `audit_logs` por ticket em ordem crescente; montar `LiveTicketDetail`.
  - Origem: `:899-1018`, `:102-147`
  - Critério de pronto: ticket inexistente mostra "Ticket não encontrado"; carregando mostra spinner.
  - Confiança: 🟢

- [ ] T-10, Cabeçalho do painel (ticket, módulo, status colorido, "Nª Edição" se maior que 1) e seção V1 (título, descrição escondida em M1 com itens, justificativa, solicitante, departamento, datas).
  - Origem: `:1793-1945`
  - Critério de pronto: cores: verde (`CONCLUÍDO`, `RECEBIMENTO`), vermelho (`REJEITADO`, `CANCELADO`), azul (outros).
  - Confiança: 🟢

- [ ] T-11, Quadro de recusa para `REJEITADO`: evento mais recente entre `GESTOR_REJECTED`, `QUOTATION_RETURNED_FOR_INFO` e `APPROVAL_REJECTED`; motivo da justificativa da aprovação ou de `details.reason`; autor ou "Aprovador da alçada"; botão "Corrigir a pendência e reenviar".
  - Origem: `:1085-1112`, `:1824-1847`
  - Critério de pronto: devolução na cotação mostra "Devolvida na Cotação por <nome> — falta de informação"; sem motivo mostra "Nenhum motivo foi registrado…".
  - Confiança: 🟢

- [ ] T-12, `ModuleDataSection` com blocos por módulo (M1 tabela de itens com código, produto, descrição, quantidade; M5 com rótulos de veículo, carga, munck e equipamentos; demais por linhas genéricas).
  - Origem: `:257-264`, `:338-840`
  - Critério de pronto: M1 multi-item mostra a tabela; campos vazios mostram "—"; datas `dd/mm/aaaa`.
  - Confiança: 🟡 (lido só o início)

- [ ] T-13, Seções V2 (fornecedores, selo "Vencedor", preço em R$), V3 (aprovação), V4 (compra), V5 (recebimento) e histórico de ações com `mapActionToDescription` (fornecedores e motivo).
  - Origem: `:1952-2224`, `:241-255`
  - Critério de pronto: seção só aparece com dado; recusa mostra "— motivo: …".
  - Confiança: 🟡 (V3 a V5 por amostragem)

- [ ] T-14, `StorageFileLink` e `StoragePhoto` (URL assinada de 1 h; some se não gerar).
  - Origem: `:266-336`
  - Critério de pronto: anexo aparece como "📎 label"; foto só depois de carregar.
  - Confiança: 🟢

### Ações

- [ ] T-15, "Editar" e "Duplicar" navegando à rota do módulo com `edit` ou `duplicate`, fechando o painel.
  - Origem: `:1065-1083`, `:1860-1880`
  - Critério de pronto: rota certa por módulo; sem rota, nada acontece.
  - Confiança: 🟢

- [ ] T-16, "Excluir" visível só para admin, com diálogo de confirmação, chamada a `deleteRequisitionClient`, toast e remoção do ticket de `entries`, `activeTickets` e `bottlenecks` em memória.
  - Origem: `:1040-1063`, `:1881-1891`, `:2232-2270`
  - Critério de pronto: falha mostra toast e mantém o painel.
  - Confiança: 🟢

### Exportação

- [ ] T-17, Diálogo de exportação com dois modos (`__ALL__` e ticket), formato padrão CSV na lista e PDF no ticket, sem PDF na lista, e resultado com tamanho e validade.
  - Origem: `:1024-1038`, `:2272-2422`
  - Critério de pronto: PDF da lista dá erro "PDF é gerado por ticket…".
  - Confiança: 🟡 (interface do diálogo por amostragem)

- [ ] T-18, Exportar a lista filtrada em CSV (`;`, 10 colunas) e JSON (`eventos`).
  - Origem: `:1205-1225`, `:1306-1334`
  - Critério de pronto: só os eventos carregados e filtrados; código do produto separado por vírgula.
  - Confiança: 🟢

- [ ] T-19, Exportar um ticket em JSON (requisição, formulário, cotação, aprovação, compra, recebimento, histórico, códigos de produto) e CSV (seção, campo, valor).
  - Origem: `:1138-1203`, `:1230-1305`
  - Critério de pronto: sem seção quando não há dado; histórico completo.
  - Confiança: 🟢

- [ ] T-20, Exportar o ticket em PDF por `generateAndSaveRequisitionPdf`, com download e link de 1 h.
  - Origem: `:1336-1361`
  - Critério de pronto: arquivo `vpreq-<ticket>-<data>.pdf`; erro aparece em toast.
  - Confiança: 🟢

- [ ] T-21, Gerar o arquivo CSV/JSON com BOM, nome `auditoria-<ticket>-<data>.<ext>`, download por âncora, link de 30 min.
  - Origem: `:1364-1379`
  - Critério de pronto: abre no Excel com acentos; URL é liberada após 30 s.
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01, `matchesQuickFilter` e contagens dos cartões. 🟡 (não existe no legado)
- [ ] TT-02, Filtros (módulo, etapa, SLA, busca) e agrupamento. 🟡
- [ ] TT-03, Deep links (`ticket`, `module`). 🟡
- [ ] TT-04, Quadro de recusa: três origens, com e sem motivo, e o evento mais recente. 🟡
- [ ] TT-05, Painel: detalhe completo, ticket inexistente, falha de leitura. 🟡
- [ ] TT-06, Exportação: CSV/JSON da lista e do ticket (conteúdo e BOM), erro de PDF na lista. 🟡
- [ ] TT-07, Exclusão: botão só para admin; sucesso; falha. 🟡
- [ ] TT-08, `mapActionToDescription` com fornecedores e motivo. 🟡
- [ ] TT-09, Atualização a cada 60 s com relógio simulado e limpeza ao sair. 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-22 **(correção, prioritária)**, Exigir papel na rota e no pacote de eventos (mesma decisão de `auditoria-e-logs` T-21); alinhar com o menu (`admin`).
  - Origem: RN-01, RN-02; `app-sidebar.tsx:103`
  - Critério de pronto: usuário sem o papel vê "sem acesso" e não recebe os dados.
  - Confiança: 🟡 · decisão: papéis permitidos.

- [ ] T-23 **(correção, prioritária)**, Tornar a exclusão segura: validar `requisitionId` como uuid e codificar o valor na consulta; **gravar um registro da exclusão** (quem, quando, ticket, resumo) fora do `cascade`; avisar no diálogo que a trilha também é apagada; avaliar trava de status (ex.: recusar `CONCLUÍDO` com compra ou recebimento) ou exclusão lógica.
  - Origem: RN-27 a RN-30; `requisitions/api.ts:131-149`; `:2239-2244`
  - Critério de pronto: id inválido é recusado; exclusão deixa registro; diálogo cita a trilha.
  - Confiança: 🟡 · decisão: exclusão física ou lógica, e a trava de status (ver `auditoria-e-logs` T-31).

- [ ] T-24 **(correção)**, Tratar erros: mensagem e "tentar de novo" na carga da lista; `try/catch` no detalhe com mensagem própria, lendo os erros de cada consulta; cancelar a resposta antiga ao trocar de ticket.
  - Origem: RN-08, RN-10, RN-11; `:885-886`, `:905-1017`
  - Critério de pronto: falha mostra aviso e botão; ticket A lento não sobrescreve o B.
  - Confiança: 🟢

- [ ] T-25 **(correção)**, Trocar `.maybeSingle()` por leitura de lista nas tabelas que podem ter mais de uma linha (aprovação por alçada, ciclos repetidos) e definir qual linha mostrar.
  - Origem: RN-10; `:928-947`
  - Critério de pronto: ticket com duas aprovações mostra a decisão correta e não some.
  - Confiança: 🟡 · decisão: qual linha vale (ver `aprovacao`).

- [ ] T-26 **(correção)**, Alinhar lista, cartões e exportação: ler a lista por ticket (não só pelos eventos carregados), ou mostrar aviso "mostrando N de M"; exportar a lista inteira filtrada (com busca no servidor ou paginação) em vez de só o carregado.
  - Origem: RN-12, RN-32; `:1389-1435`, `:1122-1124`
  - Critério de pronto: clique no cartão mostra tantos tickets quanto a contagem; "exportar todos" exporta todos.
  - Confiança: 🟡

- [ ] T-27 **(correção)**, Proteger o CSV contra injeção de fórmula: prefixar com aspa simples os campos que começam por `=`, `+`, `-` ou `@` em `csvField`.
  - Origem: RN-38; `lib/csv.ts:7-15`
  - Critério de pronto: título `=1+1` sai como `'=1+1`; teste em `csv-and-entities.test.ts`.
  - Confiança: 🟢 · cuidado: valores negativos legítimos (`-5`) passam a ter aspa; tratar números à parte.

- [ ] T-28 **(correção)**, Aplicar a regra de edição (`RASCUNHO`, `ABERTO`, `REJEITADO`) já no botão "Editar" (esconder ou desabilitar com explicação) e esconder o botão sem rota de módulo; conferir a regra também nas telas de módulo e no servidor.
  - Origem: RN-04; `:1065-1071`, `:1073-1076`, `:1860-1868`
  - Critério de pronto: ticket em compra não oferece "Editar"; ticket sem rota não mostra o botão.
  - Confiança: 🟡 · decisão: quem pode editar (dono, admin).

- [ ] T-29 **(melhoria)**, Unificar a descrição do evento: uma só função (com motivo) usada pelo servidor, pela lista e pelo painel; renomear "Tempo na etapa" para "Tempo desde o evento anterior".
  - Origem: RN-18, RN-23; `:241-255`, `logs/api.ts:386-395`
  - Critério de pronto: o mesmo evento tem o mesmo texto nas duas visões.
  - Confiança: 🟢

- [ ] T-30 **(melhoria)**, Incluir o código do produto e o status na busca; manter os filtros na URL para compartilhar a consulta.
  - Origem: RN-14; `:1393-1405`; estado de filtros (`design.md`)
  - Critério de pronto: buscar `ABC-123` acha o ticket; o link reproduz a busca.
  - Confiança: 🟡

- [ ] T-31 **(melhoria)**, Padronizar formatos nas exportações (valores e datas iguais em CSV e JSON, datas em ISO ou em fuso definido) e remover ou ligar a opção "incluir metadados".
  - Origem: RN-31, RN-35, RN-36
  - Critério de pronto: mesmo valor nos dois formatos; a opção ou funciona ou some.
  - Confiança: 🟡

- [ ] T-32 **(melhoria)**, Quebrar o `MovimentacoesPage` (lista, painel, exportação, exclusão) em módulos próprios, com a exportação em funções puras testáveis; remover `formatSla`, `formatMetricAvg` e `metricColor` duplicados do Monitor para um módulo comum.
  - Origem: RN (arquivo de 2 422 linhas); `design.md`
  - Critério de pronto: funções de exportação testadas sem a tela; sem cópias das auxiliares.
  - Confiança: 🟡

- [ ] T-33 **(melhoria)**, Registrar na trilha as exportações (quem, ticket, formato) se a auditoria exigir.
  - Origem: `design.md` (Observabilidade)
  - Critério de pronto: exportação grava um evento.
  - Confiança: 🔴 · decisão: se é requisito.

## Ordem sugerida

1. T-01 a T-04 (rota e carga), depois T-05 a T-08 (lista).
2. T-09 a T-14 (painel); T-12 e T-13 dependem de ler os trechos amostrados.
3. T-15 e T-16 (ações), depois T-17 a T-21 (exportação).
4. Testes junto de cada bloco.
5. Correções: **T-22 e T-23 primeiro** (segurança e dado). T-24 e T-25 juntas (painel); T-26 e T-27 em seguida; T-28 depende da regra de edição nas telas de módulo.
6. Melhorias T-29 a T-33 por último; T-32 antes de mexer muito na tela.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Quais papéis acessam a tela | T-22 | Negócio / admin |
| Exclusão física ou lógica, trava de status, registro da exclusão | T-23 | Negócio / jurídico |
| Qual linha de aprovação/cotação mostrar quando há várias | T-25 | Negócio |
| Quem pode editar e em que status | T-28 | Negócio |
| Se exportação deve ficar registrada | T-33 | Negócio / auditoria |

## Lacunas Pendentes (🔴)

- Seções amostradas: `ModuleDataSection` (M2, M3, M4, M6, M7), blocos V3 a V5 do painel, interface do diálogo de exportação e tratamento do clique nos cartões. Bloqueiam a confiança de T-07, T-12, T-13 e T-17.
- Conteúdo de `src/routes/__tests__` não aberto; pode haver cobertura parcial da tela.
- Telas de módulo: aceitam `duplicate` e aplicam a trava de status de `edit`? Bloqueia T-15 e T-28.
- Cascata do banco para cotações, aprovações, compras e recebimentos na exclusão não conferida. Afeta T-23.
- Comportamento da RLS por papel no painel de detalhe não testado. Afeta T-22.
