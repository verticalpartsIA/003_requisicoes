# Fluxo 4 — Compra (V4) e recebimento (V5)

> User stories derivadas das units `compra` e `recebimento` (`requirements.md`, regras `RN-xx`) e de `flowcharts/ciclo-requisicao.md`.
> Papéis: **Comprador** (acessa `/purchasing`), **Almoxarife** (acessa `/receipt`), **Admin** (acessa as duas), **Solicitante** e **Expedição** (recebem avisos).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Referências **CP** = `compra/requirements.md`; **RC** = `recebimento/requirements.md`.
> Entrada do fluxo: requisição em `COMPRA` com aprovação `approved` (ver fluxo 3). Saída: `CONCLUÍDO`, ou `COMPRA` de novo se o recebimento for recusado.

## Visão do fluxo

```
COMPRA ──comprar, sem recebimento──────────→ CONCLUÍDO
       ──comprar, com recebimento (V5)─────→ RECEBIMENTO ──conforme────────────────→ CONCLUÍDO
                                                         ──avaria / divergência───→ COMPRA (tratativa)
```

## Épico 1 — Fila de compras

### US-01 — Ver as compras aprovadas pendentes
**Como** comprador, **quero** ver as requisições aprovadas que esperam compra, **para** comprar na ordem certa.
- Critérios de aceite:
  - Dado o acesso à tela, então vejo as aprovações `approved` cuja requisição está em `COMPRA`, da decisão mais antiga para a mais nova; as demais são descartadas em silêncio. (CP RN-01) 🟢
  - Dado cada cartão, então vejo ticket, título, módulo, requisitante, data da aprovação (ou "Aprovado recentemente"), categoria, nível e o vencedor (nome, valor e critério) ou a contagem e a soma dos itens aprovados. (CP RN-05) 🟢
  - Dados os cartões de contagem, então vejo "Pendentes", "Tendem a ir para V5" e "Podem encerrar em V4"; a busca (ticket, título, solicitante) e o filtro de módulo (M1 a M6) só aparecem com a fila não vazia. (CP RN-06) 🟢
  - Dada uma requisição com itens aprovados (só M1 e M2), então a compra segue o modo "por itens"; sem itens, o modo do fornecedor vencedor. (CP RN-02) 🟢
  - 🟡 O campo "aprovado por" mostra o texto fixo "Aprovador"; o nome real não é lido (CP RN-07).

### US-02 — Acesso restrito à compra
**Como** responsável, **quero** que só `admin` e `comprador` abram a tela de compras, **para** proteger a etapa.
- Critérios de aceite:
  - Dada a rota `/purchasing`, então só `admin` e `comprador` entram. (CP RN-23) 🟢
  - Dado qualquer perfil que possa ver a requisição, então ele consegue ler a compra. (CP RN-24) 🟢
  - 🔴 O `cotador` e o `aprovador` não acessam a tela, e o `admin` pode comprar o que ele mesmo aprovou ou cotou, sem segregação (CP lacuna 12).

## Épico 2 — Registrar a compra

### US-03 — Informar pedido, nota e pagamento
**Como** comprador, **quero** registrar o número do pedido, a nota fiscal e a forma de pagamento, **para** deixar a compra documentada.
- Critérios de aceite:
  - Dado o diálogo, então o **Número do Pedido** é obrigatório; Número da NF e Forma de Pagamento são opcionais, todos em texto livre, sem formato nem unicidade. (CP RN-09) 🟢
  - Dado o fornecedor e o valor, então não são editáveis nesta etapa: no modo do vencedor vêm do vencedor; no modo por itens, são os nomes distintos dos itens aprovados (unidos por vírgula) e a soma dos preços aprovados. (CP RN-12) 🟢
  - Dado que não há fornecedor vencedor na cotação, então a compra é recusada com "Nenhum fornecedor vencedor definido nesta cotação." (CP RN-11) 🟢
  - 🟡 Em compra fracionada só cabe um número de pedido, embora o comprador possa emitir vários pedidos (CP lacuna 6).

### US-04 — Decidir se a compra segue para recebimento
**Como** comprador, **quero** escolher se a compra precisa ser conferida na chegada, **para** o almoxarife receber só o que precisa.
- Critérios de aceite:
  - Dada a categoria Bens Materiais (M1), então "Encaminhar para Recebimento (V5)?" vem marcado; nas demais categorias vem desmarcado, e eu posso inverter. (CP RN-08) 🟢
  - Dado que marco V5, então o motivo do encaminhamento é obrigatório e é gravado nas observações como "Motivo V5: <texto>". (CP RN-10) 🟢
  - 🟡 Não há campo próprio para o motivo de V5, e o Recebimento não o mostra de forma estruturada (CP lacuna 13).

### US-05 — Confirmar a compra
**Como** comprador, **quero** confirmar a compra, **para** a requisição avançar.
- Critérios de aceite:
  - Dada a confirmação, então a compra é gravada em `purchases` (uma por requisição) com aprovação, fornecedor, valor, pedido, nota, pagamento, observações, `requires_receipt` e a data. (CP RN-13) 🟢
  - Dado `requires_receipt`, então a requisição vai a `RECEBIMENTO`; sem ele, vai a `CONCLUÍDO` com a data de conclusão. (CP RN-14) 🟢
  - Dada a confirmação, então a auditoria grava `PURCHASE_CONFIRMED` com fornecedor, valor, pedido, nota, pagamento, observações e `requires_receipt`. (CP RN-15) 🟢
  - Dada uma falha de permissão ou de duplicidade, então o banner mostra mensagem e ação ("Sem permissão para registrar esta compra." etc.). (CP RN-18) 🟢
  - 🔴 São três gravações separadas (`purchases`, `requisitions`, `audit_logs`), sem transação: uma falha no meio deixa a compra gravada com a requisição ainda em `COMPRA` (CP RN-16).
  - 🔴 Repetir a compra (depois de uma devolução ou de uma correção de preço) sobrescreve o registro anterior, sem histórico, e o diálogo abre vazio (CP RN-17).

### US-06 — Avisar o solicitante e o VP Click
**Como** solicitante, **quero** saber que minha requisição foi comprada, **para** acompanhar a entrega.
- Critérios de aceite:
  - Dada a compra, então o VP Click recebe `V4` e o solicitante recebe o WhatsApp `REQUISITANTE_COMPRADO`; falha só gera aviso no console. (CP RN-20) 🟢
  - Dado `V4` com recebimento, então o VP Click conclui a tarefa de V3 e cria a tarefa "Receber: <título>" para os almoxarifes, com o link `/receipt`. (CP RN-21) 🟢
  - 🔴 Não há aviso por WhatsApp aos almoxarifes ou à expedição quando a requisição entra em `RECEBIMENTO`; só há a tarefa no VP Click (CP RN-22).

## Épico 3 — Fila de recebimento

### US-07 — Ver as entregas aguardando
**Como** almoxarife, **quero** ver as compras que esperam chegada, **para** conferir o que entrou.
- Critérios de aceite:
  - Dado o acesso à tela, então vejo as requisições em `RECEBIMENTO`, da que mudou de estado há mais tempo para a mais recente; as sem compra gravada são descartadas em silêncio. (RC RN-01) 🟢
  - Dada cada linha, então vejo ticket, título, "Pedido <número>", "N/M itens recebidos" (verde quando todos chegaram), fornecedor, requisitante e data da compra. (RC RN-04) 🟢
  - Dados os cartões "Aguardando Recebimento", "Fluxo final" e "Tratativa", então o primeiro mostra a contagem sem filtro; os outros dois são textos fixos. Busca e filtro de módulo aparecem com a fila não vazia. (RC RN-05) 🟢
  - Dada a rota `/receipt`, então só `admin` e `almoxarife` entram. (RC RN-29) 🟢

### US-08 — Conferir item a item (M1 com 2 ou mais itens)
**Como** almoxarife, **quero** marcar cada item que chegou, **para** acompanhar uma entrega em partes.
- Critérios de aceite:
  - Dado um pedido M1 com mais de um item, então os itens aparecem para marcação; com um item só, ele é tratado como as demais categorias. (RC RN-02) 🟢
  - Dada a marcação, então ela grava na hora quem e quando (`received_at`, `received_by`), sem esperar o botão "Finalizar". (RC RN-07) 🟢
  - Dada a marcação, então a tela atualiza antes da resposta e, se a gravação falhar, desfaz e mostra o erro; durante a gravação, o item fica desabilitado. (RC RN-08) 🟢
  - Dado que me enganei, então posso desmarcar a qualquer momento enquanto a requisição estiver na fila. (RC RN-09) 🟢
  - Dado o recebimento parcial, então ele é só controle visual: não muda o estado da requisição. (RC RN-11) 🟢
  - 🟡 Não existe quantidade recebida: o item é recebido por inteiro ou não é (RC RN-12).

## Épico 4 — Registrar o recebimento

### US-09 — Registrar a conformidade
**Como** almoxarife, **quero** registrar se a entrega está em ordem, **para** concluir ou devolver à compra.
- Critérios de aceite:
  - Dada a conformidade, então escolho "Em ordem" (`ok`), "Com avarias" (`damaged`) ou "Fora da especificação" (`mismatch`); sem escolha, "Selecione a conformidade do produto." (RC RN-13) 🟢
  - Dado "Com avarias" ou "Fora da especificação", então o motivo é obrigatório e o campo só aparece nesses casos. (RC RN-14) 🟢
  - Dado o entregador e a empresa transportadora, então são opcionais e em texto livre. (RC RN-15) 🟢
  - Dada a finalização, então todos os itens precisam estar marcados ("Ainda há N itens não recebidos. Marque todos antes de finalizar."), inclusive com avaria. (RC RN-10) 🟢
  - Dada a conformidade "Em ordem", então a requisição vai a `CONCLUÍDO` com a data de conclusão. (RC RN-17) 🟢
  - Dada a avaria ou divergência, então a requisição volta a `COMPRA` sem data de conclusão, para tratativa. (RC RN-17) 🟢
  - Dado o resultado, então a mensagem diz "Recebimento registrado com sucesso. Fluxo concluído." ou "Recebimento registrado com não conformidade." com "O item foi devolvido ao fluxo de compra para tratativa." (RC RN-22) 🟢
  - Dada a gravação, então a auditoria grava `RECEIPT_REGISTERED` com conformidade, entregador, empresa e observações. (RC RN-18) 🟢
  - 🔴 São três gravações separadas (`receipts`, `requisitions`, `audit_logs`), sem transação (RC RN-19).
  - 🟡 Erros do banco aparecem crus ao almoxarife, sem tradução como na compra (RC RN-23).

### US-10 — Receber de novo depois de uma devolução
**Como** almoxarife, **quero** registrar uma nova chegada depois que a compra tratou a divergência, **para** fechar o ticket.
- Critérios de aceite:
  - Dado que a requisição voltou a `RECEBIMENTO`, então posso registrar um novo recibo; ele sobrescreve o anterior. (RC RN-20) 🟢
  - 🔴 Os itens marcados antes continuam marcados na nova passagem; nada zera `received_at` (RC RN-21).
  - 🔴 Só a auditoria guarda o histórico dos recibos anteriores (RC RN-20).

### US-11 — Avisar a expedição e o solicitante
**Como** solicitante, **quero** saber quando o material chegou, **para** buscá-lo.
- Critérios de aceite:
  - Dado o recebimento, então o VP Click recebe `V5` e o WhatsApp `EXPEDICAO_RECEBIMENTO`; falha só gera aviso no console. (RC RN-24) 🟢
  - Dado o aviso, então a expedição recebe "📦 Chegou material do pedido <ticket>" (com fornecedor e solicitante) e o solicitante recebe "O material da sua requisição … chegou na expedição." (RC RN-26) 🟢
  - 🔴 O aviso é enviado também quando o recebimento é não conforme, e não informa a conformidade nem a divergência (RC RN-27, RN-28).
  - 🔴 O `V5` conclui a tarefa de "Receber" no VP Click mesmo quando a requisição volta à compra (RC RN-25).

## Épico 5 — Segurança desta etapa

### US-12 — Entender os acessos reais no banco
**Como** responsável pelo sistema, **quero** saber quem realmente consegue gravar nesta etapa, **para** decidir o que endurecer.
- Critérios de aceite (registro do comportamento atual, não do desejado):
  - Dado o banco, então `admin` e `comprador` gravam `purchases`; `admin` e `almoxarife` gravam `receipts` e atualizam a requisição em `RECEBIMENTO`. (CP RN-23; RC RN-30) 🟢
  - Dado o banco, então `admin` e `comprador` também atualizam a requisição em `ABERTO`, `COTAÇÃO`, `COMPRA` e `RECEBIMENTO`: o comprador pode mudar o estado de uma requisição em recebimento. (RC RN-31) 🟢
  - Dado `requisition_items`, então o `UPDATE` é aceito de **qualquer usuário autenticado**, sem filtro de papel; a marcação por item não tem a proteção de `receipts` e `requisitions`. (RC RN-32) 🔴
  - As funções de servidor `confirmPurchase`, `listPendingPurchases`, `registerReceipt` e `listPendingReceipts` rodam com a chave de serviço sem checar papel; a rota não as chama. (CP lacuna 11; RC lacuna 13) 🔴

## Lacunas deste fluxo

1. 🔴 Compra e recebimento são gravados em três passos sem transação (CP RN-16; RC RN-19).
2. 🔴 Compra e recibo repetidos sobrescrevem o anterior, sem histórico (CP RN-17; RC RN-20).
3. 🔴 Itens marcados continuam marcados após uma devolução (RC RN-21); não há recebimento parcial com desfecho parcial nem quantidade recebida (RC RN-10 a RN-12).
4. 🔴 Aviso "chegou material" também em recebimento não conforme; sem aviso aos almoxarifes na entrada em `RECEBIMENTO` (RC RN-27; CP RN-22).
5. 🔴 `UPDATE` em `requisition_items` aberto a qualquer autenticado (RC RN-32); funções de servidor sem checagem de papel.
6. 🟡 Valor da compra não é comparado com o valor aprovado nem com a nota fiscal; número de pedido, nota e pagamento são texto livre (CP lacunas 1, 4 e 5).
7. 🟡 Escrevi as histórias a partir dos `requirements.md`; conferi só as regras que citei, e não reli o código das telas nem as políticas SQL.
