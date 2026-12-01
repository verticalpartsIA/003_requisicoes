# movimentacoes

> Spec `requirements.md` da unit **Movimentações** (`/movimentacoes`): busca e histórico de eventos de cada requisição, detalhe do ticket em painel lateral, exportação (PDF, CSV, JSON), edição, duplicação e exclusão.
> Fontes lidas: `src/routes/movimentacoes.tsx` (2 422 linhas) em `:1-420` (tipos, auxiliares, `ModuleDataSection` início), `:842-2000` (página inteira: efeitos, exportação, filtros, lista, painel), `:2195-2285` (histórico, diálogos); **por amostragem** `:420-842` (restante de `ModuleDataSection`), `:2000-2195` (blocos de aprovação, compra e recebimento) e `:2285-2422` (interface do diálogo de exportação). Conferidos: `src/lib/requisitions.ts` (`pendencyOf`, `MODULE_ROUTES`, `OPEN_STATUSES`), `src/features/requisitions/api.ts:128-152` (`deleteRequisition`), `client.ts:36`, `app-sidebar.tsx:61,103`.
> Fora do escopo (outras units): o cálculo do pacote de eventos (`auditoria-e-logs`), o PDF (`pdf`), a edição e a duplicação nas telas de módulo (`m1`…`m6`), a regra de exclusão no servidor (`requisicoes`/`administracao`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Tela de investigação. Mostra, por ticket, a trilha de eventos (do pacote de `getLogsOverview`) agrupada e filtrável, e abre um painel lateral com os dados completos do ticket lidos direto do banco (requisição, dados do módulo, cotação, aprovação, compra, recebimento, histórico). A partir do painel, o usuário exporta o ticket, edita (vai à tela do módulo), duplica ou, sendo admin, exclui. Também recebe saltos de outras telas por `?ticket=` (Monitor SLA) e `?module=` (Analytics). 🟢

A descrição do módulo em `modules.json` ("lista de tickets do **usuário**, edição e reenvio") **não confere**: a lista é de **todos** os tickets da empresa e o menu é só de `admin`. 🟢 (`app-sidebar.tsx:103`)

## Responsabilidades

- Listar tickets com evento mais recente, ações, pior SLA, pendência atual e título/solicitante, e expandir a linha do tempo de cada um. 🟢
- Filtrar por texto, módulo, etapa, SLA e status rápido (abertos, em cotação, em aprovação, concluídos). 🟢
- Mostrar quatro cartões de resumo clicáveis com contagem por status. 🟢
- Abrir o painel de detalhe de um ticket com leitura direta do banco (RLS do usuário). 🟢
- Exportar a lista filtrada (CSV/JSON) ou um ticket (PDF, CSV, JSON). 🟢
- Levar à tela do módulo para **editar** ou **duplicar**, e mostrar o motivo da recusa com atalho "Corrigir a pendência e reenviar". 🟢
- Excluir a requisição (admin), com confirmação. 🟢
- Receber filtros por endereço (`ticket`, `module`). 🟢

## Regras de Negócio

### Acesso

- **RN-01** — A rota **não tem `AccessGuard`** e o menu "Movimentações" aparece só para `admin`. Qualquer usuário logado que digite o endereço abre a tela. 🟢 (`app-sidebar.tsx:103`; `movimentacoes.tsx` sem guarda)
- **RN-02** — A lista, os cartões e os metadados vêm de `getLogsOverview` (**chave de serviço, sem papel**): quem abrir a tela vê todos os tickets, títulos, solicitantes e códigos de produto. O **painel de detalhe** lê com `supabaseBrowser` (**sujeito à RLS**): um usuário comum só enxerga o que as políticas permitem, então o detalhe pode vir vazio ("Ticket não encontrado") para tickets que a lista mostrou. 🟢 (`:881`, `:909-950`) 🟡 comportamento exato por papel
- **RN-03** — O botão **Excluir** só aparece para `admin` (`hasRole("admin")`), e o servidor **confere o papel de novo** (consulta `user_roles` por `role=eq.admin`) antes de apagar. 🟢 (`:845`, `:1881`; `requisitions/api.ts:130-152`)
- **RN-04** — **Editar** e **Duplicar** aparecem para quem abre o painel, sem checagem de papel, dono ou status nesta tela. O comentário diz que editar só vale em `RASCUNHO`, `ABERTO` e `REJEITADO`; essa regra **não é conferida aqui** (e o botão "Editar" aparece também sem rota de módulo; o clique então não faz nada). 🟢 (`:1065-1083`, `:1860-1880`) 🔴 onde a regra de status é aplicada
- **RN-05** — **Duplicar** cria uma requisição nova pré-preenchida na tela do módulo (`?duplicate=<ticket>`) e vale em qualquer status, inclusive cancelado e concluído. 🟢 (`:1073-1083`)

### Fonte dos dados e deep links

- **RN-06** — `?ticket=<número>` preenche a busca e **abre o painel** do ticket; `?module=<Mx>` aplica o filtro de módulo. Os dois valores aceitam qualquer texto (`validateSearch` só confere que é texto). Um módulo inválido deixa a lista vazia. 🟢 (`:83-86`, `:860-873`)
- **RN-07** — O pacote de eventos é lido ao entrar e **a cada 60 s** em silêncio, com `entriesLimit` (padrão 200). "Carregar mais eventos" soma 200 por clique e refaz a chamada. Mudar o limite reinicia o intervalo. 🟢 (`:875-897`, `:1742-1753`)
- **RN-08** — **Falha de carga engolida:** erro só vai para `console.error("[logs]")`; sem dados, a tela mostra o cabeçalho e depois "Nenhum registro encontrado". 🟢 (`:885-886`, `:1564-1571`) 🔴 sem mensagem de erro nem "tentar de novo"
- **RN-09** — O painel de detalhe lê, por `ticket_number`, `requisitions`, e por `requisition_id` as tabelas `quotations` (com fornecedores), `approvals`, `purchases`, `receipts`, e `audit_logs` por `ticket_number` em ordem crescente. 🟢 (`:909-950`)
- **RN-10** — As leituras de cotação, aprovação, compra e recebimento usam `.maybeSingle()`. Se houver **mais de uma linha** (ex.: uma aprovação por alçada, ou ciclos repetidos), o cliente devolve erro e o `data` vem **nulo**: o bloco some do painel sem aviso. Os erros dessas leituras **não são lidos**. 🟡 (`:919-950`; depende de quantas linhas existem por requisição, ver units `aprovacao`/`cotacao`)
- **RN-11** — O painel **não tem tratamento de erro** (`try/finally` sem `catch`): falha de rede ou exceção deixa a promessa sem tratamento e o painel em "Ticket não encontrado". Não há proteção contra corrida: ao trocar de ticket rápido, a resposta mais lenta pode sobrescrever a do ticket atual. 🟢 (`:905-1017`)

### Lista, agrupamento e filtros

- **RN-12** — A lista é montada **só a partir dos eventos carregados**: tickets sem evento na janela dos N mais recentes **não aparecem**, mesmo existindo em `ticketMeta`. Por outro lado, os **cartões de resumo** contam **todos** os tickets de `ticketMeta`. Logo, a contagem do cartão pode não bater com o que a lista mostra ao clicar. 🟢 (`:1389-1435`) 🟡 impacto prático
- **RN-13** — Filtros de módulo, etapa e SLA são **sobre o evento** (não sobre o ticket). Um ticket aparece se algum evento passar; as ações mostradas (e a contagem "N ações") são só as que passaram. O pior SLA do ticket é calculado sobre os eventos filtrados. 🟢 (`:1389-1418`, `:1576-1580`)
- **RN-14** — Busca textual (minúsculas, contém) em: ticket, descrição, ator, departamento do ator, ação (código), solicitante e título. **Não** busca por código de produto, apesar de o pacote trazer `productCodes`, nem por status. 🟢 (`:1393-1405`) 🟡 o comentário do pacote de logs diz que o código de produto é a chave do ERP, mas só a exportação o usa
- **RN-15** — Status rápido: `OPEN` = qualquer status de `OPEN_STATUSES` (`GESTOR`, `ABERTO`, `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`); `COTAÇÃO`, `APROVAÇÃO`, `CONCLUÍDO` por igualdade. Clicar de novo no cartão ativo desfaz (🟡 não vi o tratamento do clique, `:1461-1495`). 🟢 (`:211-239`)
- **RN-16** — A ordem dos tickets é a do primeiro evento (o mais recente) de cada um. A linha do tempo expandida mostra os eventos em ordem cronológica, com ponto colorido pelo SLA do evento. 🟢 (`:1410-1416`, `:1676`)
- **RN-17** — Cada linha mostra a **pendência** do status atual (`pendencyOf`): ex.: "Falta ciência do gestor", "Falta aprovação da alçada", "Falta receber o material", "Concluído — nada pendente"; status desconhecido mostra o próprio texto. 🟢 (`lib/requisitions.ts:129-165`)
- **RN-18** — O texto "Tempo na etapa" de cada evento é o tempo **desde o evento anterior** da mesma requisição (ver `auditoria-e-logs`, RN-33), não o tempo dentro da etapa. 🟢 (`logs/api.ts:370-382`) 🟡 rótulo enganoso
- **RN-19** — A seta "Próxima etapa" entre eventos é só decoração; aparece mesmo quando o evento seguinte é da mesma etapa. 🟢 (`:1726-1731`)

### Painel de detalhe

- **RN-20** — Cabeçalho: ticket, módulo, status (verde para `CONCLUÍDO` e `RECEBIMENTO`, vermelho para `REJEITADO` e `CANCELADO`, azul nos demais) e, se a edição for maior que 1, "Nª Edição". 🟢 (`:1793-1820`)
- **RN-21** — Se o status é `REJEITADO`, mostra um quadro vermelho com quem recusou e o motivo: pega o **evento de recusa mais recente** entre `GESTOR_REJECTED`, `QUOTATION_RETURNED_FOR_INFO` e `APPROVAL_REJECTED`; o motivo vem da justificativa da aprovação ou de `details.reason`; sem nada, "Nenhum motivo foi registrado". Se não há evento mas a decisão da aprovação é `rejected`, o autor é "Aprovador da alçada". 🟢 (`:1085-1112`, `:1824-1847`)
- **RN-22** — O painel mostra as seções V1 (requisição), dados do módulo, V2 (cotação, com selo de vencedor), V3 (aprovação), V4 (compra), V5 (recebimento) e o histórico de ações. A seção só aparece se houver dado. 🟢 (`:1895-2224`) 🟡 V3 a V5 por amostragem
- **RN-23** — O histórico no painel usa `mapActionToDescription`, que acrescenta ao rótulo: " — N fornecedores" e, para `GESTOR_REJECTED`, `QUOTATION_RETURNED_FOR_INFO` (campo `reason`) e `APPROVAL_REJECTED` (campo `justification`), " — motivo: …". É **uma segunda função de descrição**, diferente da do servidor (que só acrescenta fornecedores). A lista e o painel descrevem o mesmo evento de formas diferentes. 🟢 (`:241-255`; `logs/api.ts:386-395`)
- **RN-24** — Arquivos anexos e fotos vêm de URLs assinadas do Storage, válidas por **1 hora**, no balde `travel-docs` por padrão (o balde pode ser passado). Falha em gerar a URL **some** o anexo sem aviso. 🟢 (`:266-336`)
- **RN-25** — Os dados do módulo são desenhados por `ModuleDataSection`, com blocos próprios por módulo (M1: tabela de itens; M5 com rótulos de veículo, carga, munck e equipamentos). Quando um módulo não tem bloco, usa linhas genéricas. 🟡 (`:372-840`, lido só o início) 🔴 conferir cobertura de M2, M3, M4, M6 e M7
- **RN-26** — Datas do painel são convertidas para texto `pt-BR` no **fuso do navegador** já na leitura (viram texto, não data), e a **data da recusa** e a "decisão" ficam como texto. Consequência: as exportações trazem a data como texto local, não ISO. 🟢 (`:973-1011`)

### Exclusão

- **RN-27** — Excluir pede confirmação ("Esta ação é irreversível…") e então chama `deleteRequisition`, que **apaga a requisição** e, por cascata do banco, tudo o que depende dela (cotações, aprovações, compras, recebimentos e a **trilha de auditoria**). O texto do diálogo lista cotações, aprovações, compras e recebimentos, **não cita a trilha**. 🟢 (`:2239-2244`; `requisitions/api.ts:146-149`; `audit_logs` `on delete cascade`) 🟡 cascata das demais tabelas não conferida aqui
- **RN-28** — A exclusão **não grava evento** (nem a trilha de quem excluiu, quando, e o quê). Depois do sucesso a tela tira o ticket da lista, dos ativos e dos gargalos **em memória**; o `ticketMeta` e os cartões **não** são atualizados até a próxima carga de 60 s. 🟢 (`:1048-1057`) 🔴 sem registro da exclusão
- **RN-29** — O servidor monta a exclusão com `requisitions?id=eq.${requisitionId}` **sem codificar** o valor; o campo é `z.string()` sem formato de uuid. Um valor com `&` e outros filtros poderia ampliar o filtro do `DELETE`. Exige admin, o que reduz o risco, mas não o elimina. 🟢 (`requisitions/api.ts:131-149`) 🟡 exploração depende do comportamento do PostgREST
- **RN-30** — **Sem trava de status** na exclusão: apaga requisição em qualquer estado, inclusive `CONCLUÍDO` com compra e recebimento. 🟢 (`api.ts:137-151`)

### Exportação

- **RN-31** — Dois modos: **lista filtrada** (`__ALL__`, formato padrão CSV; sem PDF) e **ticket** (formato padrão PDF; CSV e JSON). O diálogo mostra uma opção "incluir metadados" (estado `exportIncludeMetadata`) que **não é usada** pela exportação. 🟢 (`:1031-1038`, `:1114-1381`) 🟡 o controle visual não foi lido (`:2285+`)
- **RN-32** — A exportação da **lista** exporta só os eventos **já carregados e filtrados** (até `entriesLimit`), apesar do rótulo "Todos os eventos do filtro atual". Para exportar tudo, o usuário precisa antes carregar tudo. 🟢 (`:1122-1124`, `:2281-2282`)
- **RN-33** — A exportação de **um ticket** usa o detalhe rico quando o painel está aberto no mesmo ticket; senão cai no formato de eventos. Pelo botão do painel sempre há detalhe. 🟢 (`:1121`)
- **RN-34** — Colunas: lista (ticket, código do produto, módulo, etapa, ação, descrição, solicitante, título, responsável, data); ticket em CSV (seção, campo, valor, com linhas de cotação, aprovação, compra, recebimento e histórico de **tamanhos de coluna diferentes**); ticket em JSON (cotação, aprovação, compra, recebimento, histórico, dados do formulário, códigos de produto). 🟢
- **RN-35** — Valores em reais saem como texto formatado no JSON (`"R$ 1.234,50"`) e como número com ponto no CSV (`1234.50`); datas saem como texto `pt-BR`. **Formatos misturados entre os dois.** 🟢 (`:1131-1132`, `:1248`, `:1264`)
- **RN-36** — Arquivos CSV e JSON recebem **BOM** (`U+FEFF`) para o Excel, o nome é `auditoria-<ticket>-<aaaa-mm-dd>.<ext>` e o link vive 30 minutos no resultado; a data do nome vem de `toISOString` (**UTC**). 🟢 (`:1364-1379`)
- **RN-37** — **PDF:** gerado no navegador (`generateAndSaveRequisitionPdf`), **salvo no Storage** e baixado; o resultado mostra tamanho e validade de 1 hora. Cada exportação em PDF grava um arquivo novo no Storage (sem verificar duplicados aqui). 🟢 (`:1336-1361`; ver unit `pdf`)
- **RN-38** — A exportação em CSV monta as linhas com `csvRow` (`lib/csv.ts`): separador **`;`** (padrão do Excel pt-BR), aspas dobradas quando o campo tem `;`, aspas ou quebra de linha. **Não há proteção contra injeção de fórmula**: um valor começando por `=`, `+`, `-` ou `@` (título, motivo, nome de fornecedor digitados por usuários) é gravado como veio e o Excel pode executá-lo ao abrir. 🟢 (`lib/csv.ts:7-15`) 🟡 impacto real. O CSV usa `;` e o JSON/BOM seguem o padrão do Excel.
- **RN-39** — O PDF por ticket falha com mensagem se pedido na lista ("PDF é gerado por ticket…"); erros de PDF aparecem em `toast`. 🟢 (`:1337-1341`, `:1357-1359`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar tickets por evento mais recente, com pior SLA e pendência | Must | Cada ticket mostra título, solicitante, "N ações", último evento e pendência |
| RF-02 | Expandir a linha do tempo de um ticket | Must | Eventos em ordem cronológica, com ator, papel, departamento, data e tempo |
| RF-03 | Filtrar por texto, módulo, etapa, SLA e status rápido | Must | Lista reage sem nova chamada |
| RF-04 | Abrir o detalhe completo do ticket em painel lateral | Must | Mostra V1 a V5, dados do módulo e histórico |
| RF-05 | Receber `?ticket=` e `?module=` | Should | Abre o painel/filtra ao chegar do Monitor SLA ou do Analytics |
| RF-06 | Exportar a lista filtrada (CSV, JSON) | Should | Baixa arquivo com os eventos filtrados |
| RF-07 | Exportar um ticket (PDF, CSV, JSON) | Must | Baixa arquivo; PDF também fica no Storage |
| RF-08 | Mostrar a recusa e o motivo, com atalho para corrigir | Must | `REJEITADO` mostra quem, motivo e botão que abre a tela do módulo |
| RF-09 | Editar e duplicar levando à tela do módulo | Should | Navega com `?edit=` ou `?duplicate=` |
| RF-10 | Excluir a requisição (admin) com confirmação | Should | Só admin vê; servidor confere o papel; ticket some da lista |
| RF-11 | Carregar mais eventos | Should | Soma 200 e mostra "N de M" |
| RF-12 | Atualizar a lista a cada 60 s | Could | Sem recarregar a página |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Lista e metadados de todos os tickets a qualquer logado (sem papel na função e na rota) | `logs/api.ts:164`; `movimentacoes.tsx` | 🟢 |
| Segurança | Exclusão com papel conferido no servidor | `requisitions/api.ts:139-144` | 🟢 |
| Segurança | Id da exclusão sem codificação nem formato | `requisitions/api.ts:131`, `:146` | 🟢 |
| Segurança | Anexos por URL assinada de 1 h, lidas com a sessão do usuário | `:266-336` | 🟢 |
| Integridade | Exclusão apaga a trilha por cascata e não deixa registro | `:2239-2244`; `requisitions/api.ts` | 🟢 |
| Integridade | Painel de detalhe com `maybeSingle()` e erros não lidos | `:919-950` | 🟢 |
| Performance | Chamada completa de 6 leituras a cada 60 s por usuário | `:892`; `logs/api.ts:167` | 🟢 |
| Performance | Cada exclusão e exportação refaz trabalho no navegador (PDF por rasterização) | `:1343` | 🟡 |
| Disponibilidade | Falhas de carga e de detalhe sem mensagem ao usuário | `:885-886`, `:1014-1017` | 🟢 |
| Usabilidade | Navegação por endereço (`ticket`, `module`) entre telas | `:83-86` | 🟢 |
| Testabilidade | Sem testes da rota; lógica de exportação e filtros dentro do componente (~600 linhas) | `src/routes/__tests__` | 🟡 (conteúdo da pasta não listado) |

> Inferido a partir do código. Validar com a operação.

## Critérios de Aceitação

```gherkin
Dado que o Monitor SLA mostra o ticket M1-000105 como gargalo
Quando o usuário clica nele
Então /movimentacoes?ticket=M1-000105 abre com a busca preenchida e o painel do ticket aberto

Dado um ticket REJEITADO por devolução na cotação
Quando o painel abre
Então aparece "Devolvida na Cotação por <nome> — falta de informação", o motivo e o botão "Corrigir a pendência e reenviar"

Dado um admin no painel de um ticket
Quando clica em Excluir e confirma
Então a requisição é excluída (e a trilha junto), o painel fecha e o ticket sai da lista

Dado um usuário sem papel de admin que força o endereço /movimentacoes
Quando a página abre
Então hoje vê a lista de todos os tickets, mas não vê o botão Excluir   # comportamento atual, ver lacuna 1

Dado 300 eventos na base e o limite de 200
Quando o usuário exporta a lista
Então o arquivo traz só os 200 carregados   # comportamento atual, ver lacuna 5

Dado que a chamada ao servidor falha
Quando a tela carrega
Então hoje aparece "Nenhum registro encontrado", sem erro   # comportamento atual, ver lacuna 4
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Lista e linha do tempo por ticket | Must | Razão de ser da tela |
| Detalhe V1 a V5 e histórico | Must | Única visão completa do ticket |
| Recusa com motivo e atalho de correção | Must | Evita ticket parado sem explicação |
| Exportação do ticket | Must | Prestação de contas e envio ao ERP |
| Filtros e deep links | Should | Navegação a partir de outras telas |
| Exportar a lista filtrada | Should | Auditoria em massa |
| Duplicar | Should | Atalho de trabalho |
| Excluir | Should | Operação administrativa, destrutiva |
| Carregar mais, atualização a cada 60 s | Could | Conveniência |

> Prioridade inferida pela posição no fluxo e pelas telas que apontam para esta.

## Lacunas e Riscos

1. 🔴 **Sem checagem de papel** na rota e no pacote de eventos; o menu só esconde o item. Qualquer logado vê a lista e os metadados de todos os tickets.
2. 🔴 **Excluir apaga a trilha** (cascata) sem registrar quem excluiu, e o diálogo não avisa; sem trava de status; id sem codificação no servidor.
3. 🔴 **Editar/duplicar sem regra nesta tela:** a trava de status e de dono não é conferida aqui; falta confirmar nas telas de módulo.
4. 🔴 **Falhas engolidas** na lista (aparece "Nenhum registro") e no painel (aparece "Ticket não encontrado").
5. 🔴 **"Exportar todos" exporta só o carregado**; **lista só com os eventos carregados**; **cartões contam todos**: três números que podem divergir.
6. 🟡 **`maybeSingle()`** em tabelas que podem ter mais de uma linha por requisição: blocos somem em silêncio.
7. 🟡 **Corrida no painel** ao trocar de ticket rápido (sem cancelamento).
8. 🟡 **Duas funções de descrição de evento** (servidor e `mapActionToDescription`), com textos diferentes; "Tempo na etapa" é na verdade "tempo desde o evento anterior".
9. 🟡 **Busca não cobre código de produto nem status**, embora o pacote traga o código.
10. 🟡 **Formatos misturados nas exportações** (valores e datas); a opção "incluir metadados" não tem efeito.
11. 🔴 **Injeção de fórmula em CSV:** confirmada a ausência de proteção em `csvField`; campos de texto livre vão direto ao arquivo.
12. 🟡 **Arquivo de 2 422 linhas** com lógica de exportação, filtros, carga e tela juntas; sem testes visíveis.
13. 🔴 **Cobertura:** `ModuleDataSection` (blocos de M2, M3, M4, M6, M7), as seções V3 a V5 do painel e a interface do diálogo de exportação foram lidos por amostragem; o tratamento do clique nos cartões de resumo e o conteúdo de `src/routes/__tests__` não foram conferidos.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/movimentacoes.tsx` | `Route`/`validateSearch`, `MovimentacoesPage` (efeitos, `handleExport`, `handleDelete`, `handleNavigateEdit/Duplicate`, filtros, agrupamento, lista, painel, diálogos) | 🟢 |
| `src/routes/movimentacoes.tsx` | `mapActionToDescription`, `matchesQuickFilter`, `slaBadge`, `formatSla`, `formatMetricAvg`, `StorageFileLink`, `StoragePhoto` | 🟢 |
| `src/routes/movimentacoes.tsx` | `ModuleDataSection` e as seções V3 a V5 | 🟡 amostragem |
| `src/lib/requisitions.ts` | `pendencyOf`, `MODULE_ROUTES`, `OPEN_STATUSES` | 🟢 |
| `src/features/requisitions/api.ts`, `client.ts` | `deleteRequisition`, `deleteRequisitionClient` | 🟢 |
| `src/features/logs/api.ts` | `getLogsOverview` (fonte dos eventos; ver unit `auditoria-e-logs`) | 🟢 |
| `src/features/pdf/client.ts` | `generateAndSaveRequisitionPdf` (ver unit `pdf`) | 🟡 só a chamada |
| `src/lib/csv.ts` | `csvField`, `csvRow` | 🟢 |
| `src/lib/excel-table.ts` | `excelTable` (classes de tabela) | 🟡 só o uso |
