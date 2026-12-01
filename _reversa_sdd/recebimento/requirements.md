# recebimento

> Spec `requirements.md` da unit **V5 — Recebimento** (conferência física da entrega, recebimento parcial por item em M1 e encerramento do ticket ou devolução à Compra).
> Fontes lidas: `src/routes/receipt.tsx` (555 linhas, por inteiro), `src/features/receipts/client.ts` (159 linhas, por inteiro), `src/features/receipts/api.ts` (224 linhas, por inteiro), `database/001` (tabela `receipts` e tipo `receipt_condition`), `002` (`:225-264` e `:336-347`, políticas), `007` (políticas de `requisition_items`), `024` (colunas de recebimento por item), e de `whatsapp/server.ts` (`:412-437`) e `vpclick/server.ts` (`:355-381`) os trechos de `EXPEDICAO_RECEBIMENTO`, `V4` e `V5`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

V5 é a etapa em que o almoxarife (ou o `admin`) **confere a entrega** de uma compra que o comprador encaminhou ao Recebimento (status `RECEBIMENTO`). Informa a conformidade (em ordem, com avarias, fora da especificação), opcionalmente o entregador e a empresa, e, em M1 com 2 ou mais itens, marca **item a item** o que já chegou. 🟢

O resultado é binário: **em ordem** conclui o ticket (`CONCLUÍDO`); **avaria ou divergência** devolve a requisição à `COMPRA` para tratativa. 🟢 Não há quantidade recebida, foto, nota fiscal conferida nem estoque: a conferência é uma declaração de conformidade. 🟢

## Responsabilidades

- Listar as requisições em `RECEBIMENTO` que têm compra registrada, com busca e filtro por módulo. 🟢
- Mostrar o contexto da entrega: ticket, título, pedido, fornecedor, requisitante, data da compra e NF. 🟢
- Em M1 com 2+ itens de produto, permitir marcar cada item como recebido ou não, com gravação imediata. 🟢
- Registrar a conformidade, o entregador, a empresa e o motivo da divergência. 🟢
- Gravar o recibo em `receipts` e mover a requisição a `CONCLUÍDO` ou de volta a `COMPRA`. 🟢
- Gravar a auditoria `RECEIPT_REGISTERED` e avisar VP Click (`V5`), a expedição e o requisitante por WhatsApp. 🟢
- Restringir o acesso a `admin` e `almoxarife`. 🟢

## Regras de Negócio

### Fila

- **RN-01** — A fila traz as requisições com `status = RECEBIMENTO`, da que mudou de estado há mais tempo para a mais recente (`updated_at` crescente); as que não têm linha em `purchases` são descartadas em silêncio. 🟢 (`client.ts:15-24`, `:58-62`)
- **RN-02** — Para M1, a tela lê os itens de `requisition_items` com `item_type = produto`, na ordem de `sort_order`; **só se houver mais de um** item eles aparecem para marcação parcial. M1 com um item único é tratado como as demais categorias (tudo ou nada). 🟢 (`client.ts:35-56`, `:79`)
- **RN-03** — A categoria vem do módulo, em minúsculas e com acento ("produto", "viagem", "serviço", "manutenção", "frete"; qualquer outro "locação"). No recebimento, `category` é usado como o texto do módulo nas notificações. 🟢 (`client.ts:4-13`, `receipt.tsx:183`)
- **RN-04** — Cada linha mostra ticket, título, "Pedido <número>" quando existe, "N/M itens recebidos" (verde quando todos chegaram) para M1 com itens, fornecedor, requisitante e data da compra. 🟢 (`receipt.tsx:333-379`)
- **RN-05** — Há três cartões: "Aguardando Recebimento" (contagem **sem filtro**), "Fluxo final" e "Tratativa" (textos fixos, sem número). Busca por ticket, título ou solicitante e filtro por módulo (M1 a M6) só aparecem com a fila não vazia. 🟢 (`receipt.tsx:249-314`)
- **RN-06** — O recibo anterior, se existir, **não** é lido na fila do cliente: `receiptId` é sempre `null`. 🟢 (`client.ts:66`)

### Recebimento por item (somente M1 com 2+ itens)

- **RN-07** — Marcar ou desmarcar um item grava de imediato `requisition_items.received_at` (agora ou `null`) e `received_by` (usuário atual ou `null`), sem esperar o botão "Finalizar". 🟢 (`client.ts:88-98`)
- **RN-08** — A tela atualiza **antes** da resposta (otimista) e, se a gravação falhar, desfaz a marcação e mostra o erro ("Não foi possível atualizar o item." ou a mensagem do erro). Durante a gravação, o checkbox do item fica desabilitado. 🟢 (`receipt.tsx:109-143`)
- **RN-09** — A marcação é **reversível a qualquer momento** enquanto a requisição estiver na fila: não há trava depois de gravada. 🟢
- **RN-10** — Para finalizar, **todos** os itens precisam estar marcados: "Ainda há N itens não recebidos. Marque todos antes de finalizar." (singular para 1). Vale também para a conformidade "com avarias" ou "fora da especificação". 🟢 (`receipt.tsx:156-164`)
- **RN-11** — As marcações por item **não mudam o estado da requisição**: o recebimento parcial é só controle visual do almoxarifado até a finalização. 🟢 (`024`, cabeçalho)
- **RN-12** — O item recebido guarda quem e quando, mas **a quantidade recebida não existe**: o item é recebido por inteiro ou não é. 🟢 (`024`, `client.ts:88-98`)

### Registro do recebimento

- **RN-13** — A **conformidade** é obrigatória e tem três valores: "Em ordem" (`ok`), "Com avarias" (`damaged`), "Fora da especificação" (`mismatch`). Sem escolha: "Selecione a conformidade do produto." 🟢 (`receipt.tsx:146-149`, `:214-219`)
- **RN-14** — Com avarias ou fora da especificação, o **motivo** é obrigatório: "Preencha o motivo da divergência antes de enviar." na tela, e "Descreva o problema ou divergência antes de finalizar." no cliente. O campo só aparece nesses casos; com "Em ordem" o texto digitado antes é **enviado mesmo assim** se o usuário trocar de volta (o estado `notes` não é limpo ao mudar a conformidade). 🟢 (`receipt.tsx:150-153`, `:527-539`, `client.ts:108-110`)
- **RN-15** — Entregador e empresa são opcionais, texto livre, sem `maxLength`. 🟢 (`receipt.tsx:482-498`)
- **RN-16** — Gravar o recibo é um `upsert` em `receipts` (sem `onConflict` explícito, que cai na chave única `requisition_id`) com: requisição, compra, entregador, empresa, conformidade, observações e `received_at = agora`. O `received_by` **não é enviado**, mas a coluna tem padrão `auth.uid()` (`alter column received_by set default auth.uid()`), então o recibo traz o usuário que o gravou. 🟢 (`client.ts:119-127`, `002:41-42`)
- **RN-17** — Depois: a requisição vai a **`CONCLUÍDO`** com `completed_at = agora` se `ok`, ou a **`COMPRA`** com `completed_at = null` se `damaged` ou `mismatch`. 🟢 (`client.ts:130-138`)
- **RN-18** — Grava `RECEIPT_REGISTERED` (`old_status` lido, `new_status` o novo) com conformidade, entregador, empresa e observações. A falha da auditoria só gera `console.warn`; as demais falhas lançam. 🟢 (`client.ts:140-153`)
- **RN-19** — São **três escritas separadas** (`receipts`, `requisitions`, `audit_logs`), sem transação e sem conferir quantas linhas mudaram. 🟢 (`client.ts:119-153`)
- **RN-20** — **Receber de novo sobrescreve o recibo:** o `upsert` troca todos os campos do `receipts` anterior (conformidade, observações, entregador, data). Acontece depois de uma devolução à Compra e nova compra e nova chegada. O que foi gravado antes só sobrevive em `audit_logs`. 🟡 (`client.ts:119-127`; o retorno à `RECEBIMENTO` vem da unit `compra`)
- **RN-21** — **O que acontece com as marcações por item numa devolução não está tratado:** os itens marcados continuam com `received_at`, e na nova passagem por `RECEBIMENTO` já aparecem marcados. 🟡 (nenhum código zera `received_at`; busca em `src`)
- **RN-22** — A mensagem de resultado é "Recebimento registrado com sucesso. Fluxo concluído." para `ok`; para os demais, "Recebimento registrado com não conformidade." seguida de "O item foi devolvido ao fluxo de compra para tratativa." Os avisos aparecem **depois** de recarregar a fila. 🟢 (`receipt.tsx:195-204`)
- **RN-23** — Erros ao gravar viram um `toast.error` com a mensagem do erro, ou "Não foi possível registrar o recebimento."; **não há tradução** por código (permissão, duplicidade), ao contrário de V4. O erro do Postgres aparece cru. 🟢 (`receipt.tsx:205-208`)

### Notificações

- **RN-24** — Depois da gravação: VP Click `V5` e WhatsApp `EXPEDICAO_RECEBIMENTO`, ambos sem esperar; falha só gera `console.warn`. 🟢 (`receipt.tsx:178-194`)
- **RN-25** — No VP Click, `V5` conclui a tarefa de V4 (a de "Receber"); **não** tem ramo para a devolução à Compra: a tarefa é concluída mesmo quando o recebimento foi não conforme. 🟢 (`vpclick/server.ts:377-381`; o cliente envia `V5` independentemente da conformidade, `receipt.tsx:178`)
- **RN-26** — `EXPEDICAO_RECEBIMENTO` envia "📦 Chegou material do pedido <ticket>" (com fornecedor e solicitante) aos usuários com o papel `expedicao` e, **separadamente**, "O material da sua requisição … chegou na expedição." ao requisitante, se o número dele não estiver entre os da expedição. 🟢 (`whatsapp/server.ts:416-437`)
- **RN-27** — O aviso `EXPEDICAO_RECEBIMENTO` é disparado **também quando o recebimento é não conforme**: a expedição e o requisitante recebem "chegou material" mesmo que o material tenha sido devolvido à Compra por avaria ou divergência. 🟢 (`receipt.tsx:186-194` sem condição; `server.ts:416-437`)
- **RN-28** — O aviso informa o fornecedor da compra, mas **não** informa a conformidade nem a divergência. 🟢 (`server.ts:420-422`)

### Acesso

- **RN-29** — A rota `/receipt` só abre para `admin` e `almoxarife` (`AccessGuard`). 🟢 (`receipt.tsx:235`)
- **RN-30** — No banco, `admin` e `almoxarife` gravam `receipts` (`receipts_manage_almoxarife`) e atualizam a requisição em `RECEBIMENTO` (`requisitions_update_almoxarife`). Qualquer perfil que veja a requisição lê o recibo (`receipts_select_authorized`). 🟢 (`002:254-264`, `:336-347`)
- **RN-31** — Por acréscimo, `admin` e `comprador` também atualizam a requisição enquanto ela está em `ABERTO`, `COTAÇÃO`, `COMPRA` **ou `RECEBIMENTO`**: o comprador pode mudar o estado de uma requisição em recebimento. 🟢 (`002:230-240`)
- **RN-32** — `requisition_items` aceita `UPDATE` de **qualquer usuário autenticado**, sem filtro de papel nem de dono; a marcação por item não tem a proteção que `receipts` e `requisitions` têm. 🟢 (`007:44-45`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar entregas em `RECEBIMENTO` com busca e filtro | Must | RN-01 a RN-06 |
| RF-02 | Mostrar fornecedor, pedido, NF, requisitante e data da compra | Must | RN-04, RN-05 |
| RF-03 | Registrar a conformidade com motivo obrigatório em divergência | Must | RN-13, RN-14 |
| RF-04 | Concluir o ticket ou devolvê-lo à Compra | Must | RN-17 |
| RF-05 | Gravar `RECEIPT_REGISTERED` | Must | RN-18 |
| RF-06 | Marcar o recebimento item a item em M1 com 2+ itens | Should | RN-02, RN-07 a RN-12 |
| RF-07 | Exigir todos os itens marcados para finalizar | Should | RN-10 |
| RF-08 | Registrar entregador e empresa (opcionais) | Could | RN-15 |
| RF-09 | Avisar a expedição e o requisitante; fechar a tarefa do VP Click | Should | RN-24 a RN-28 |
| RF-10 | Restringir o acesso a `admin` e `almoxarife` | Must | RN-29 a RN-32 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Acesso à tela por papel (`admin`, `almoxarife`) e escrita em `receipts` e na requisição restrita aos mesmos papéis no banco | `receipt.tsx:235`, `002:254-264`, `:342-347` | 🟢 |
| Segurança | **`registerReceipt` e `listPendingReceipts` (server functions, service role) não verificam sessão nem papel**; a rota importa só os tipos de `api.ts` e usa as versões `*Client` | `api.ts:108-224`, `receipt.tsx:37-44` | 🟢 |
| Segurança | `requisition_items` aceita `UPDATE` por qualquer autenticado: a marcação por item pode ser feita por quem não é almoxarife | `007:44-45` | 🟢 |
| Integridade | Um recibo por requisição (`UNIQUE requisition_id`), gravado por `upsert` | `001:156`, `client.ts:119-127` | 🟢 |
| Integridade | **Três escritas sem transação**: falha entre `receipts` e `requisitions` deixa o recibo gravado com a requisição ainda em `RECEBIMENTO` (e a repetição sobrescreve) | `client.ts:119-153` | 🟢 |
| Integridade | Um `UPDATE` na requisição bloqueado por RLS afeta zero linhas sem erro e a tela mostra sucesso | `client.ts:131-138` | 🟡 |
| Integridade | O motivo obrigatório é imposto só na tela e no cliente; o banco aceita `damaged` e `mismatch` sem `notes` | `001:154-166` | 🟢 |
| Auditoria | `receipts.received_by` por padrão da coluna (`auth.uid()`, não enviado pelo cliente); ator também em `audit_logs` (trigger `set_audit_actor`) e nos itens (`requisition_items.received_by`) | `client.ts:119-127`, `002:41-42` | 🟢 |
| Resiliência | Notificações fire-and-forget; auditoria só com aviso | `receipt.tsx:178-194`, `client.ts:153` | 🟢 |
| Desempenho | A fila faz 2 a 3 consultas em cascata, sem paginação; recarregada após cada recebimento. Cada marcação de item é uma gravação, sem lote | `client.ts:15-83`, `:88-98` | 🟢 |
| Usabilidade | Marcação otimista com reversão; estado de "salvando" por item; exigência de itens completos antes de finalizar | `receipt.tsx:109-164` | 🟢 |

> Inferido a partir do código. Validar com almoxarifado, compras e expedição.

## Critérios de Aceitação

```gherkin
Cenário: Listar entregas pendentes
  Dado uma requisição em "RECEBIMENTO" com compra registrada
  Quando o almoxarife abre "/receipt"
  Então vê o ticket com fornecedor, pedido, requisitante e data da compra

Cenário: Receber em ordem
  Dado uma entrega de um item único
  E a conformidade "Em ordem"
  Quando o almoxarife clica em "Finalizar Recebimento"
  Então o recibo é gravado
  E a requisição vai a "CONCLUÍDO" com data de conclusão
  E é gravado "RECEIPT_REGISTERED"
  E aparece "Recebimento registrado com sucesso. Fluxo concluído."

Cenário: Receber com avaria
  Dado a conformidade "Com avarias" e o motivo "Embalagem rompida"
  Quando o almoxarife finaliza
  Então a requisição volta a "COMPRA" sem data de conclusão
  E aparece "O item foi devolvido ao fluxo de compra para tratativa."

Cenário: Avaria sem motivo
  Dado a conformidade "Com avarias" e o motivo em branco
  Quando o almoxarife finaliza
  Então vê "Preencha o motivo da divergência antes de enviar."

Cenário: Sem conformidade
  Dado nenhuma conformidade escolhida
  Quando o almoxarife finaliza
  Então vê "Selecione a conformidade do produto."

Cenário: Recebimento parcial por item
  Dado um M1 com 3 itens
  Quando o almoxarife marca 2 deles
  Então a linha mostra "2/3 itens recebidos"
  E as marcações ficam gravadas sem finalizar o ticket

Cenário: Finalizar com item pendente
  Dado um M1 com 3 itens e 2 marcados
  Quando o almoxarife finaliza
  Então vê "Ainda há 1 item não recebido. Marque todos antes de finalizar."

Cenário: Falha ao marcar um item
  Dado que a gravação da marcação falha
  Quando o almoxarife marca o item
  Então a marcação é desfeita na tela
  E aparece o erro

Cenário: Aviso à expedição
  Dado um recebimento finalizado
  Então a expedição recebe "Chegou material do pedido"
  E o requisitante recebe "chegou na expedição"

Cenário: Recebimento com avaria também avisa
  Dado um recebimento "Com avarias"
  Quando finalizado
  Então a expedição e o requisitante recebem o mesmo aviso de chegada

Cenário: Acesso restrito
  Dado um usuário sem os papéis "admin" ou "almoxarife"
  Quando abre "/receipt"
  Então vê "Acesso restrito"
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Registrar o recebimento e mover a requisição | Must | Etapa V5 do fluxo |
| Conformidade e motivo da divergência | Must | Define conclusão ou devolução |
| Devolução à Compra em não conformidade | Must | Único tratamento de avaria |
| Auditoria `RECEIPT_REGISTERED` | Must | Rastro do ciclo |
| Fila com busca e filtro | Should | Operação diária |
| Recebimento por item (M1 com 2+ itens) | Should | Migração `024` atende pedido de usuário |
| Notificações | Should | Não bloqueiam |
| Entregador e empresa | Could | Opcionais |
| Server functions de `api.ts` | Won't | Sem chamador |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Aviso de chegada em recebimento não conforme (RN-27):** a expedição e o requisitante recebem "chegou material" mesmo com a entrega recusada por avaria. Intencional, ou o aviso deveria variar com a conformidade?
2. **Tarefa do VP Click concluída em não conformidade (RN-25):** `V5` conclui a tarefa de "Receber" mesmo quando a requisição volta à Compra; ao receber de novo, a tarefa não é recriada (a compra cria uma nova só se `V4` com recebimento for chamada de novo). Qual é o comportamento desejado?
3. **Marcações por item depois de uma devolução (RN-21):** os itens seguem marcados como recebidos quando a requisição volta a `RECEBIMENTO`. O que deve ocorrer com um lote recusado?
4. **Recebimento parcial sem desfecho parcial (RN-10, RN-11):** não dá para fechar o ticket com parte dos itens, nem devolver só os itens avariados; a avaria vale para o ticket inteiro e exige todos os itens marcados. Como o almoxarifado trata uma entrega com um item errado e outro bom?
5. **Sem quantidade recebida (RN-12):** o item é recebido por inteiro ou não; a quantidade conferida não existe, nem comparação com a quantidade comprada ou com a NF.
6. **Itens só em M1 e só com 2+ itens (RN-02):** M2 a M6 e M1 de item único são "tudo ou nada". M3 (serviço) e M4 (manutenção) normalmente não chegam a V5 (`defaultV5 = false` na Compra). Há política para eles?
7. **Recibo sobrescrito (RN-20):** receber de novo apaga o recibo anterior (condição, motivo, entregador); só `audit_logs` guarda o histórico. Há necessidade de manter cada ocorrência?
8. **`receipts.received_by` regravado a cada recebimento (RN-16, RN-20):** a coluna é preenchida pelo padrão `auth.uid()`; como o `upsert` não a envia, em uma **regravação** o valor anterior permanece (o padrão só vale em `INSERT`), e o recibo pode mostrar quem recebeu na primeira passagem, não na última. 🟡 Não executado.
9. **Sem transação (RN-19):** falha entre as escritas deixa o recibo gravado com a requisição em `RECEBIMENTO`.
10. **Marcação por item aberta a qualquer autenticado (RN-32):** a política de `UPDATE` de `requisition_items` não filtra papel; quem não é almoxarife pode, em tese, marcar itens como recebidos pelo cliente da API.
11. **Comprador pode mudar a requisição em `RECEBIMENTO` (RN-31):** a política `requisitions_update_comprador` inclui esse estado; é necessário, ou herança?
12. **Erro cru ao gravar (RN-23):** sem tradução de erro (permissão, duplicidade, chave estrangeira), ao contrário de V4; o almoxarife pode ver o texto do Postgres.
13. **Server functions sem sessão:** `registerReceipt` e `listPendingReceipts` escrevem e leem com service role sem checar papel; a rota não as chama. `listPendingReceipts` traz `receiptId` real, enquanto a versão do cliente devolve sempre `null`.
14. **Sem anexo, foto ou assinatura:** a conformidade é uma declaração sem evidência. É suficiente para avaria e divergência?
15. **Notas em "Em ordem" (RN-14):** observações digitadas antes de trocar para "Em ordem" são gravadas.
16. **Testes:** não há teste de `receipts` nem de `/receipt` (as menções a `RECEBIMENTO` em `m1-products.test.tsx`, `modules.test.tsx` e `tickets-table.test.tsx` tratam de outras unidades).
17. **Cobertura:** não li `lib/requisitions.ts`, `logs/api.ts`, `analytics` nem `movimentacoes` em relação a `RECEIPT_REGISTERED` (unidades vizinhas), nem o trigger de auditoria além do citado em `002`, nem se há função SQL de recebimento atômico.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/receipts/client.ts` | `listPendingReceiptsClient`, `markReceiptItemClient`, `registerReceiptClient`, `getCategory` | 🟢 |
| `src/features/receipts/api.ts` | `listPendingReceipts`, `registerReceipt`, tipos `PendingReceiptItem`, `ReceiptLineItem` | 🟢 |
| `src/routes/receipt.tsx` | `ReceiptPage`, `toggleItemReceived`, `handleSubmit`, `openReceiptForm`, `conditionLabel` | 🟢 |
| `database/001_initial_schema.sql`, `002`, `007`, `024` | tabela `receipts`, tipo `receipt_condition`, políticas, colunas `received_at`/`received_by` de `requisition_items` | 🟢 |
| `src/features/whatsapp/server.ts` | `EXPEDICAO_RECEBIMENTO`, `REQUISITANTE_RECEBIDO` | 🟢 |
| `src/features/vpclick/server.ts` | estágios `V4` (tarefa "Receber") e `V5` | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `listPendingReceipts` e `registerReceipt` devem verificar token e papel (`almoxarife`/`admin`).
- **P6 — Corrigir.** Cada recibo deve ser guardado como ocorrência; ao devolver à compra, as marcações `received_at`/`received_by` dos itens são zeradas.
- **P4 — Intencional.** O `UPDATE` de `requisition_items` aberto a qualquer autenticado é **aceito** (intencional).
- **P11 — Corrigir.** O aviso `EXPEDICAO_RECEBIMENTO` varia com a conformidade (em ordem × avaria/divergência) e os almoxarifes recebem WhatsApp ao entrar em `RECEBIMENTO`.
- **P5 — Intencional.** Recebimento em três gravações sem transação foi aceito (risco aceito).
