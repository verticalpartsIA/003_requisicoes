# Perguntas para Validação — 01_VP_Requisicoes

> Gerado pelo Revisor em 2026-11-29. Modo de resposta: **chat**. Todas as 15 foram respondidas em 2026-11-29 e estão registradas abaixo.
> São 15 perguntas, escolhidas entre as ~350 marcas 🔴 das specs. Cada uma é uma decisão que só o negócio ou quem opera o sistema pode tomar. As demais lacunas ficam em `gaps.md`.
> Tipos de resposta: **Intencional** (a spec passa a registrar como decisão confirmada), **Corrigir** (vira tarefa de correção, sem alterar o código agora) ou **Investigar** (fica 🔴).

---

## Pergunta 1 — Funções de servidor sem verificação de quem chama

**Contexto:** 25 das 42 funções de servidor rodam com a chave de serviço (sem RLS) e não verificam sessão nem papel: cotação (`saveQuotationSuppliers`, `finalizeQuotation`…), aprovação (`approveRequisition`, `rejectRequisition`), compra e recebimento (`confirmPurchase`, `registerReceipt`), `updateRequisition`, as 6 do Omie (inclui `criarRequisicaoCompraOmie`, que escreve no ERP), `notifyWhatsappStage`, `notifyVpClickStage`, `enviarWhatsAppComando` e `getDashboardData`.
**Spec afetada:** `_reversa_sdd/openapi/server-functions.yaml`, `_reversa_sdd/permissions.md`
**Pergunta:** Isso é intencional (as telas já controlam o acesso e o sistema é interno) ou deve virar tarefa de correção (verificar token e papel em cada função)?
**Impacto:** Se for correção, cada `tasks.md` ganha uma tarefa de segurança; se for intencional, a spec registra a decisão e o risco aceito.

**Resposta:** ✅ Respondida — **Corrigir**. Verificar token e papel em cada uma das 25 funções sem verificação.

## Pergunta 2 — Pilha de erro exibida no 500

**Contexto:** `server.js:234-241` responde 500 com `[DEBUG] Erro:` e a pilha completa no corpo, para qualquer visitante.
**Spec afetada:** `deploy-e-build/requirements.md` (RN-17, lacuna 1)
**Pergunta:** Manter assim (depuração) ou trocar por resposta genérica e deixar a pilha só no log?
**Impacto:** Define se a tarefa T-20 de `deploy-e-build/tasks.md` é "correção" ou "decisão mantida".

**Resposta:** ✅ Respondida — **Corrigir**. Resposta genérica ao visitante; pilha só no log.

## Pergunta 3 — Link rápido de aprovação: quem recebe e quem pode decidir

**Contexto:** só recebe o link quem tem `approval_tier` **exatamente igual** ao nível da aprovação (aprovador de tier maior e `admin` ficam sem aviso). A decisão pelo link aprova o ticket inteiro (nunca item a item) e não bloqueia o aprovador de aprovar o que ele mesmo solicitou.
**Spec afetada:** `aprovacao/requirements.md` (RN-22, RN-27), `whatsapp-sla-links-rapidos/requirements.md` (RN-08), `user-stories/03-aprovacao-e-link-rapido.md`
**Pergunta:** Quem tem tier maior (e o `admin`) deve receber o link? E deve haver bloqueio de autoaprovação?
**Impacto:** Muda a regra de destinatários e a validação em `quick_decide_approval`.

**Resposta:** ✅ Respondida — **Corrigir (parcial) + 🔴**. Enviar o link rápido também a quem tem alçada maior e ao admin. Autoaprovação: sem decisão (🔴).
> ⚠️ Interpretação do Revisor: a resposta marcou 'Enviar a tier maior e admin', 'Manter como está' e 'Investigar'. Adotei a 1ª opção para os destinatários e mantive a autoaprovação como 🔴. Confirmar.

## Pergunta 4 — Leitura e escrita abertas a qualquer usuário autenticado

**Contexto:** (a) em `comando_pedidos`, qualquer usuário autenticado lê e apaga os pedidos de todos os vendedores, e qualquer perfil abre `/comando`; (b) em `requisition_items`, qualquer autenticado faz `UPDATE` (marcação de recebimento), sem filtro de papel.
**Spec afetada:** `quadro-comando-m7/requirements.md` (lacunas 2 e 3), `recebimento/requirements.md` (RN-32)
**Pergunta:** Essas aberturas são intencionais (equipe pequena) ou o acesso deve ser restringido por papel ou por dono?
**Impacto:** Define o conjunto de políticas RLS na reimplementação.

**Resposta:** ✅ Respondida — **Intencional**. Acesso aberto a qualquer autenticado (pedidos do M7 e UPDATE em requisition_items) é aceito.

## Pergunta 5 — Gravações em vários passos, sem transação

**Contexto:** a aprovação do ticket inteiro, a compra, o recebimento e a ciência do gestor gravam em 2 ou 3 passos separados (por exemplo `purchases`, `requisitions`, `audit_logs`). Uma falha no meio deixa o registro em estado parcial (ex.: aprovação `approved` com a requisição ainda em `APROVAÇÃO`, escondida da fila). Só a decisão por item (`decide_approval_items`) é atômica.
**Spec afetada:** `aprovacao` RN-11, `compra` RN-16, `recebimento` RN-19, `gestor-departamento` RN-25
**Pergunta:** Já houve caso real de requisição "presa" por falha no meio? A reimplementação deve passar tudo a funções SQL atômicas, como `decide_approval_items`?
**Impacto:** Decide se as tarefas de gravação viram uma função SQL transacional por etapa.

**Resposta:** ✅ Respondida — **Intencional**. Gravações em vários passos, sem transação, são aceitas (risco aceito).

## Pergunta 6 — Compra e recibo repetidos sobrescrevem o anterior

**Contexto:** quando a requisição volta a `COMPRA` (devolução do recebimento ou correção de preço), a nova compra sobrescreve pedido, nota e pagamento anteriores; o novo recibo sobrescreve o antigo; e os itens marcados como recebidos continuam marcados na nova passagem por `RECEBIMENTO`. Só `audit_logs` guarda o histórico.
**Spec afetada:** `compra` RN-17, `recebimento` RN-20 e RN-21
**Pergunta:** Basta o histórico da auditoria, ou cada compra e cada recibo devem ser guardados? E ao devolver à compra, as marcações dos itens devem ser zeradas?
**Impacto:** Muda o modelo de dados de `purchases` e `receipts` e o fluxo de devolução.

**Resposta:** ✅ Respondida — **Corrigir**. Guardar cada compra e cada recibo (histórico por ocorrência) e zerar as marcações dos itens ao devolver à compra.
> ⚠️ Interpretação do Revisor: a resposta marcou também 'Manter como está'. Adotei as duas ações concretas. Confirmar.

## Pergunta 7 — Critério de vitória da cotação

**Contexto:** o comprador escolhe "Menor Preço", "Melhor Prazo" ou "Preço + Prazo", mas o critério é só um rótulo: no modo padrão nada o aplica, e na cotação fracionada só pré-seleciona e nem é gravado.
**Spec afetada:** `cotacao/requirements.md` (RN-18, RN-33), `user-stories/02-cotacao-e-alcada.md`
**Pergunta:** O critério deve decidir o vencedor, ser só um registro informativo, ou ser removido?
**Impacto:** Muda o requisito RF-13 da unit (hoje "Won't").

**Resposta:** ✅ Respondida — **Corrigir**. O critério de vitória passa a decidir o vencedor (e a ser gravado nos dois modos).

## Pergunta 8 — Aviso urgente ao gestor só na viagem

**Contexto:** só a requisição de viagem (M2) dispara `GESTOR_URGENT` no VP Click. M3 e M4 permitem urgência `URGENT` (e M4 sobe sozinha para `URGENT` com "Máquina parada") sem nenhum aviso urgente.
**Spec afetada:** `requisicoes-m3-servicos` RN-02, `requisicoes-m4-manutencao` RN-04 e RN-07, `user-stories/01-requisicao-e-ciencia-do-gestor.md`
**Pergunta:** É intencional que só viagem tenha o aviso urgente? M4 com máquina parada deveria avisar?
**Impacto:** Pode adicionar a regra de aviso urgente a M3, M4 ou a todos os módulos.

**Resposta:** ✅ Respondida — **Corrigir**. Estender o aviso urgente ao gestor a M3 e M4 (inclusive M4 com máquina parada).

## Pergunta 9 — Proteções e auditoria do painel de administração

**Contexto:** o painel ativo permite ao admin tirar o próprio papel `admin`, deixar um usuário sem papel e criar aprovador sem alçada (essas proteções existem só em código morto). Nenhuma ação administrativa (papéis, alçada, aprovador, limites, inativar, excluir) grava auditoria.
**Spec afetada:** `administracao/requirements.md` (RN-12, RN-42), `user-stories/06-administracao.md`
**Pergunta:** O painel deve impor essas três proteções e registrar auditoria administrativa?
**Impacto:** Adiciona regras e uma tabela ou ação de auditoria administrativa.

**Resposta:** ✅ Respondida — **Corrigir (parcial)**. Auditar as ações de administração. As três proteções do painel (papel mínimo, não tirar o próprio admin, alçada obrigatória) ficam como estão.
> ⚠️ Interpretação do Revisor: 'Auditar ações de admin' + 'Manter como está' lidos como: auditar sim; proteções mantidas. Confirmar.

## Pergunta 10 — Mudanças que não alcançam o que já existe

**Contexto:** (a) mudar os limites das alçadas não recalcula o nível das aprovações já criadas; (b) trocar o aprovador designado de um colaborador não muda as requisições já criadas (o carimbo vale só na criação), embora a mensagem diga que "as requisições deste colaborador irão para ele".
**Spec afetada:** `administracao` RN-15 e RN-37
**Pergunta:** Os dois comportamentos estão certos, ou aprovações e requisições pendentes devem ser recalculadas/redirecionadas?
**Impacto:** Define se há uma rotina de reprocessamento ao mudar limites ou aprovador.

**Resposta:** ✅ Respondida — **Corrigir (parcial)**. Só corrigir a mensagem de sucesso (não prometer efeito imediato). Limites e aprovador designado continuam sem reprocessar o que já existe.

## Pergunta 11 — Avisos de recebimento

**Contexto:** a expedição e o solicitante recebem "chegou material" também quando o recebimento é recusado por avaria ou divergência (e o aviso não informa a conformidade). Os almoxarifes não recebem WhatsApp ao entrar em `RECEBIMENTO`, só a tarefa no VP Click.
**Spec afetada:** `recebimento` RN-26 a RN-28, `compra` RN-22
**Pergunta:** O aviso deve variar com a conformidade? Os almoxarifes devem receber WhatsApp na entrada em `RECEBIMENTO`?
**Impacto:** Altera as mensagens e os destinatários de `EXPEDICAO_RECEBIMENTO`.

**Resposta:** ✅ Respondida — **Corrigir**. O aviso 'chegou material' varia com a conformidade, e os almoxarifes recebem WhatsApp ao entrar em RECEBIMENTO.

## Pergunta 12 — O Dashboard não tem spec

**Contexto:** a tela inicial (`src/routes/index.tsx`, `src/features/dashboard/api.ts` e `client.ts`, `src/components/tickets-table.tsx`; cerca de 570 linhas) não tem unit. O Scout não a listou. `getDashboardData` roda sem verificação (pergunta 1).
**Spec afetada:** novo `_reversa_sdd/dashboard/` (não existe); `traceability/code-spec-matrix.md`
**Pergunta:** Quer que eu gere a unit `dashboard` (requirements, design e tasks) agora, antes de fechar a Revisão?
**Impacto:** Sobe a cobertura da matriz e fecha a única parte funcional sem spec.

**Resposta:** ✅ Respondida — **Gerar**. Gerar a unit dashboard agora.

## Pergunta 13 — Dois deploys por push e acesso SSH

**Contexto:** cada push em `main` dispara o workflow do GitHub (validação por SSH, senha em segredo do GitHub, com `reset --hard` e escrita no `.htaccess`) e, separadamente, o painel da Hostinger (que publica de fato). O workflow "verde" não prova que o painel publicou.
**Spec afetada:** `deploy-e-build/requirements.md` (RN-27, lacunas 2 e 3)
**Pergunta:** Manter os dois deploys? O workflow deve passar a conferir a versão publicada e usar chave SSH em vez de senha?
**Impacto:** Define as tarefas T-21 a T-24 de `deploy-e-build`.

**Resposta:** ✅ Respondida — **Intencional**. Manter os dois deploys e o acesso SSH por senha.

## Pergunta 14 — Quadro de Comando (M7): ligação, exclusão e validação

**Contexto:** o pedido M7 não se liga a nenhuma requisição (`requisition_id` sem uso) e não entra em cotação, aprovação ou compra; a ação de excluir existe mas nenhuma tela a chama; e as respostas do formulário público não são validadas no servidor (qualquer objeto com o token vale).
**Spec afetada:** `quadro-comando-m7/requirements.md` (RN-09, RN-13, lacunas 8 e 12)
**Pergunta:** O M7 deve continuar isolado? Deve haver exclusão e validação no servidor?
**Impacto:** Muda o escopo do M7 na reimplementação.

**Resposta:** ✅ Respondida — **Intencional**. M7 continua isolado, sem ligação a requisição, sem tela de exclusão e sem validação no servidor.

## Pergunta 15 — Segredos e endereços fixos no código

**Contexto:** o gateway Evolution tem URL padrão em IP fixo com HTTP (sem TLS) e chave padrão no código do M7 (`evolutionConfig`); a função SQL do aviso de SLA traz URL, chave e instância dentro dela (com `evo_apikey` vazio e o comentário "PREENCHER antes de aplicar em produção"); `comandoPublicUrl` cai num domínio padrão da Hostinger fora do navegador.
**Spec afetada:** `whatsapp-sla-links-rapidos` RN-03 e RN-04, `quadro-comando-m7` lacuna 10
**Pergunta:** Essa chave padrão e esse endereço ainda são válidos em produção? Os avisos de SLA estão realmente enviando (chave preenchida no banco)?
**Impacto:** Define se há risco de segredo exposto e se o aviso de SLA funciona hoje.

**Resposta:** ✅ Respondida — **Investigar**. Não se sabe se a chave padrão ainda vale nem se o aviso de SLA está enviando. Permanece 🔴.
