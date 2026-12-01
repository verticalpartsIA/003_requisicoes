# Fluxo 3 — Aprovação financeira, decisão por item e link rápido do WhatsApp

> User stories derivadas das units `aprovacao` e `whatsapp-sla-links-rapidos` (`requirements.md`, regras `RN-xx`) e de `flowcharts/aprovacao-e-link-rapido.md`.
> Papéis: **Aprovador** (papel `aprovador` com `approval_tier` 1, 2 ou 3), **Admin**, **Comprador** e **Solicitante**.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Referências **AP** = `aprovacao/requirements.md`; **WA** = `whatsapp-sla-links-rapidos/requirements.md`.
> Entrada do fluxo: requisição em `APROVAÇÃO` com uma aprovação `pending` (ver fluxo 2). Saída: `COMPRA` (aprovada, total ou parcial) ou `REJEITADO`.

## Visão do fluxo

```
APROVAÇÃO ──aprovar (ticket inteiro)────────────────→ COMPRA
          ──decidir item a item (atômico)───────────→ COMPRA (total ou parcial)  /  REJEITADO (todos reprovados)
          ──link rápido do WhatsApp (ticket inteiro)→ COMPRA  /  REJEITADO
```

## Épico 1 — Fila de aprovação

### US-01 — Ver as aprovações que eu posso decidir
**Como** aprovador, **quero** ver a fila de aprovações pendentes da minha alçada, **para** decidir o que é meu.
- Critérios de aceite:
  - Dado que sou `admin`, então vejo todas as aprovações pendentes. (AP RN-03) 🟢
  - Dado que sou `aprovador`, então vejo só as de nível menor ou igual ao maior `approval_tier` dos meus papéis. (AP RN-03) 🟢
  - Dada uma aprovação cuja requisição já não está em `APROVAÇÃO`, então ela some da lista, sem aviso. (AP RN-04) 🟢
  - Dada a tela, então vejo três cartões de contagem (níveis 1, 2 e 3) sobre a fila sem filtros e filtros por busca (ticket, título, solicitante), módulo (M1 a M6) e alçada. (AP RN-06) 🟢
  - Dada a rota `/approval?req=<id>`, então o diálogo da decisão abre direto; se o item já foi decidido aparece "Esse item não está mais disponível — provavelmente já foi decidido." (AP RN-01) 🟢
  - 🟡 Um aprovador sem `approval_tier` não vê nada, e a tela não avisa (AP RN-03).

### US-02 — Entender o que estou aprovando
**Como** aprovador, **quero** ver nível, justificativa, fornecedores e critério da cotação, **para** decidir com segurança.
- Critérios de aceite:
  - Dado o diálogo, então vejo o nível, a justificativa do requisitante, o resumo de M5 (se for frete), o critério de vitória e os fornecedores com o vencedor. (AP RN-08) 🟢
  - Dada uma requisição M1, então a tela busca o custo médio de cada código no Omie e mostra "Custo médio", "Sem histórico de compra na Omie" ou "Produto não encontrado no Omie"; é só informativo. (AP RN-19) 🟢

## Épico 2 — Decisão do ticket inteiro

### US-03 — Aprovar a requisição
**Como** aprovador, **quero** aprovar a requisição, **para** a compra ser feita.
- Critérios de aceite:
  - Dada a aprovação, então a justificativa é opcional. (AP RN-09) 🟢
  - Dada a aprovação, então `approvals` recebe `approved`, justificativa, data e aprovador, a requisição vai a `COMPRA` e a auditoria grava `APPROVAL_GRANTED`. (AP RN-10) 🟢
  - Dada a aprovação, então os compradores recebem `COMPRA_APROVADA`, o solicitante recebe `REQUISITANTE_APROVADO_FINANCEIRO` e o VP Click recebe `V3_approved`; falha nos avisos não desfaz a decisão. (AP RN-12) 🟢
  - 🔴 Aprovação e requisição são duas gravações separadas, sem transação: uma falha entre as duas deixa a aprovação `approved` com a requisição ainda em `APROVAÇÃO`, escondida da fila (AP RN-11 e lacuna 6).

### US-04 — Reprovar a requisição
**Como** aprovador, **quero** reprovar explicando o motivo, **para** o solicitante saber o que fazer.
- Critérios de aceite:
  - Dada a reprovação, quando a justificativa está em branco, então a tela recusa ("Informe uma justificativa para reprovar a requisição."). (AP RN-09) 🟢
  - Dada a reprovação, então `approvals` recebe `rejected`, a requisição vai a `REJEITADO` e a auditoria grava `APPROVAL_REJECTED`. (AP RN-10) 🟢
  - Dada a reprovação, então o solicitante recebe `REQUISITANTE_REPROVADO_FINANCEIRO` com o motivo e o VP Click recebe `V3_rejected`. (AP RN-12) 🟢

## Épico 3 — Decisão item a item

### US-05 — Aprovar ou reprovar cada item
**Como** aprovador, **quero** decidir cada item de uma requisição de produtos ou viagem, **para** aprovar só o que faz sentido.
- Critérios de aceite:
  - Dados os itens (só M1 e M2 têm itens de aprovação), então cada item recebe Aprovar ou Reprovar. (AP RN-05, RN-13) 🟢
  - Dado "Confirmar", então ele só habilita com todos os itens decididos e, havendo item reprovado, com o motivo preenchido ("Informe o motivo da reprovação — ele é enviado ao requisitante."). (AP RN-13) 🟢
  - Dado o lote, então posso usar "Aprovar todos" e "Reprovar todos" (ou "…do filtro"), decidir os itens marcados e restringir o lote por fornecedor; uma confirmação mostra a contagem e o valor aprovado e reprovado. (AP RN-14) 🟢

### US-06 — Gravar a decisão por item de forma segura
**Como** aprovador, **quero** que a decisão por item seja gravada de uma vez, **para** não ficar pela metade.
- Critérios de aceite:
  - Dada a função `decide_approval_items`, então tudo acontece numa transação única, com as políticas de acesso do usuário. (AP RN-15) 🟢
  - Dada uma aprovação já decidida por outra pessoa, então a gravação é recusada ("…por outra pessoa — atualize a página."). (AP RN-15) 🟢
  - Dado um usuário sem alçada para o nível, então recusa ("Você não tem alçada para aprovar o nível N."). (AP RN-15) 🟢
  - Dado que faltam decisões, então recusa ("Decida todos os N itens antes de confirmar."). (AP RN-15) 🟢
  - Dado que todos os itens foram reprovados, então a aprovação é `rejected` e a requisição `REJEITADO`; caso contrário a aprovação é `approved` e a requisição vai a `COMPRA`. (AP RN-15) 🟢
  - Dada a decisão, então cada item guarda decisão, observação e data, e o item da requisição fica `approved` ou `rejected`. (AP RN-15, RN-16) 🟢

### US-07 — Avisar sobre a aprovação parcial
**Como** solicitante, **quero** saber quais itens foram reprovados e por quê, **para** refazer o pedido deles.
- Critérios de aceite:
  - Dada uma aprovação parcial, então o solicitante recebe `REQUISITANTE_APROVADO_PARCIAL` com a lista de itens reprovados (código, descrição, quantidade e fornecedor), o total e o motivo. (AP RN-18; WA RN-16) 🟢
  - Dada uma lista com mais de 15 itens reprovados, então a mensagem lista 15 e resume o resto ("+N outro(s)"). (WA RN-16) 🟢
  - 🟡 A mesma observação é gravada em todos os itens, inclusive nos aprovados (AP RN-16).
  - 🔴 O total e o nível da aprovação não são recalculados depois de itens reprovados: relatórios e a Compra que leiam o total veem o valor cheio (AP RN-17, lacuna 4).

## Épico 4 — Link rápido de aprovação (WhatsApp, sem login)

### US-08 — Receber o link de aprovação no WhatsApp
**Como** aprovador, **quero** receber um link no WhatsApp quando uma cotação precisa da minha aprovação, **para** decidir pelo celular.
- Critérios de aceite:
  - Dado o aviso `APROVACAO_PENDENTE`, então cada aprovador da alçada recebe a mensagem com o próprio link. (AP RN-21; WA RN-31) 🟢
  - Dado o valor, então recebem os aprovadores com `approval_tier` **exatamente igual** ao nível; aprovadores de tier maior e o `admin` não recebem. (AP RN-22; WA RN-13) 🟢
  - Dado que a emissão do link falha, então a mensagem sai com o link normal do sistema (`/approval?req=`). (AP RN-21) 🟢
  - 🔴 Aprovador de tier maior e `admin` ficam sem aviso. Intencional? (AP lacuna 1)

### US-09 — Ver o resumo sem entrar no sistema
**Como** aprovador, **quero** abrir o link e ver o resumo da aprovação sem fazer login, **para** decidir rápido.
- Critérios de aceite:
  - Dado o link válido, então vejo nível, valor total, título, módulo, justificativa, solicitante, quantidade de itens e fornecedores. (AP RN-24; WA RN-33) 🟢
  - Dado um link inválido, usado, expirado ou de aprovação já decidida, então vejo a mensagem correspondente ("Link inválido.", "Este link já foi usado.", "Este link expirou (validade de 24 horas). Abra o sistema para decidir.", "Esta aprovação já foi decidida."). (AP RN-25) 🟢
  - Dada a página, então ela não é indexada pelos buscadores (`noindex,nofollow`). (WA RN-40) 🟢

### US-10 — Decidir pelo link
**Como** aprovador, **quero** aprovar ou reprovar pelo link, **para** não depender do computador.
- Critérios de aceite:
  - Dado o link, então ele vale 24 horas, é de uso único e está amarrado a uma aprovação e a um aprovador; só o hash do token fica no banco. (AP RN-23; WA RN-05) 🟢
  - Dada a decisão, então a função `quick_decide_approval` trava link e aprovação e recusa link usado, expirado ou aprovação já decidida. (AP RN-26) 🟢
  - Dada a decisão, então a alçada do dono do link é revalidada na hora (admin, ou `aprovador` com `approval_tier` igual ou maior que o nível). (WA RN-07) 🟢
  - Dado que reprovo, então o motivo é obrigatório (até 1000 caracteres). (AP RN-28) 🟢
  - Dada a decisão, então a auditoria grava `APPROVAL_GRANTED` ou `APPROVAL_REJECTED` com o dono do link como ator e `via = whatsapp_quick_link`. (WA RN-37) 🟢
  - Dada a decisão, então a própria página dispara os mesmos avisos do fluxo logado (VP Click e WhatsApp), sem bloquear. (AP RN-28; WA RN-38) 🟢
  - Dado um erro de negócio, então a mensagem em português vem da função e aparece como está. (AP RN-29) 🟢

### US-11 — Saber o que o link não faz
**Como** aprovador, **quero** saber que o link decide o ticket inteiro, **para** não aprovar itens sem querer.
- Critérios de aceite:
  - Dado um ticket com itens, então o link aprova ou reprova **todos** de uma vez; não há decisão parcial pelo link. (AP RN-24, RN-27) 🟢
  - Dada a decisão pelo link, então o total não é recalculado. (AP RN-27) 🟢
  - 🔴 O aprovador sabe que está aprovando todos os itens? (AP lacuna 3)

## Épico 5 — Segurança e limites dos avisos

### US-12 — Entender os riscos do link e dos avisos
**Como** responsável pelo sistema, **quero** conhecer os riscos, **para** decidir o que endurecer.
- Critérios de aceite (registro de comportamento atual, não de requisito desejado):
  - Quem tem o link aprova ou reprova dinheiro **sem login**, e o texto com o token em claro fica no histórico do WhatsApp do aprovador e nos logs da Evolution. (WA RN-06) 🟢 🟡
  - Não há limite de tentativas por endereço nem registro de acessos; a segurança está nos 256 bits do token. (WA RN-34) 🟡
  - Cada nova emissão **não invalida** links anteriores do mesmo aprovador e aprovação; vários links ativos coexistem. (WA RN-32) 🟢
  - A função que envia os avisos (`notifyWhatsappStage`) não verifica token nem papel, de propósito, porque a página pública do link precisa chamá-la depois de decidir. (WA RN-01, RN-02) 🟢
  - Não há deduplicação: reabrir, reenviar ou repetir a ação manda o aviso de novo. (WA RN-19) 🟡
  - Os avisos dependem de o navegador chamar a função depois da ação; se a pessoa fechar a página, o aviso se perde. (WA RN-21) 🟡
  - A decisão pelo link não bloqueia o aprovador de aprovar uma requisição que ele mesmo solicitou. (WA RN-08) 🔴

## Lacunas deste fluxo

1. 🔴 Aprovação do ticket inteiro sem transação; falha no meio esconde a requisição da fila (AP RN-11).
2. 🔴 Decisão simultânea no caminho do ticket inteiro: o segundo aprovador pode gravar a requisição sem conseguir gravar a aprovação (AP lacuna 7).
3. 🔴 Quem tem tier maior e o `admin` não recebem o link rápido (AP RN-22).
4. 🔴 Total e nível não recalculados após itens reprovados (AP RN-17).
5. 🔴 Autoaprovação não é bloqueada pelo link rápido (WA RN-08).
6. 🟡 Links de uso único, mas sem limite de tentativas e com token em claro no histórico do WhatsApp (WA RN-06, RN-34).
7. 🟡 Escrevi as histórias a partir dos `requirements.md`; conferi só as regras que citei, e não reli as funções SQL (`031`, `036`).
8. 🟡 Os avisos de SLA (a cada 4 horas, só para o solicitante, 168 h de janela) pertencem à unit `whatsapp-sla-links-rapidos` mas não entram aqui; ficam para o fluxo de acompanhamento, se você quiser um.
