# requisicoes-m1-produtos, Tarefas de Implementação

> Sequência executável para reimplementar a unit M1 a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha são aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `requisition_items`, `audit_logs` e trigger `generate_ticket_number` existentes (ver `_reversa_sdd/erd-complete.md`)
- [ ] Bucket de storage `travel-docs` criado, com política que permita upload autenticado em `m1/<uid>/`
- [ ] Variáveis `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` e `SUPABASE_SERVICE_ROLE_KEY` definidas (a edição usa service-role)
- [ ] Clients Omie disponíveis: validar produto, posição de estoque e pedido de venda (unit `estoque-omie`)
- [ ] Clients de notificação disponíveis: `notifyVpClickClient` e `notifyWhatsappClient` (units `vpclick` e `whatsapp-sla-links-rapidos`)
- [ ] Sessão e perfil via `useAuth` (unit `autenticacao-e-papeis`)

## Tarefas

- [ ] T-01, Criar a rota `/products` com `validateSearch` aceitando `editTicketNumber` e `duplicateTicketNumber`
  - Origem no legado: `src/routes/products.tsx:104`
  - Critério de pronto: a rota carrega e lê os dois parâmetros opcionais
  - Confiança: 🟢

- [ ] T-02, Definir tipos `RequestKind` (`consumo|revenda|estoque`), `ItemDraft` e `StockInfo`
  - Origem no legado: `src/routes/products.tsx:77-100`
  - Critério de pronto: tipos compilam e cobrem todos os campos de `module_data.items[]`
  - Confiança: 🟢

- [ ] T-03, Implementar a triagem de tipo ao abrir "Nova Requisição"
  - Origem no legado: `products.tsx:880-925`
  - Critério de pronto: nenhum campo de item aparece antes da escolha (RF-01)
  - Confiança: 🟢

- [ ] T-04, Implementar o formulário de item (nome, quantidade, descrição, especificações técnicas, marca, modelo, links de referência, sugestão de compra online, foto) com `saveDraft` e as validações RN-09 a RN-11
  - Origem no legado: `products.tsx:538-585`, limites em `:1243` e `:1280`
  - Critério de pronto: nome 1 a 200 caracteres, descrição 5 a 1000, quantidade > 0; links vazios descartados
  - Confiança: 🟢

- [ ] T-05, Implementar a validação de código no Omie e o preenchimento do nome
  - Origem no legado: `products.tsx:496-535`
  - Critério de pronto: código válido preenche o nome e marca `draftCodeValidated`; código obrigatório só em `estoque` (RN-04)
  - Confiança: 🟢

- [ ] T-06, Para `estoque`, consultar a posição no Omie e guardar `stock_snapshot`; falha invalida o código e limpa o nome; não travar quantidade
  - Origem no legado: `products.tsx:508-531`, `:552-560`, CHANGELOG #127
  - Critério de pronto: item só entra com snapshot; pedir mais do que falta para o mínimo é aceito (RN-05, RN-06)
  - Confiança: 🟢

- [ ] T-07, Para `revenda`, verificar o pedido de venda no Omie e guardar `{ numero, vendedor }`
  - Origem no legado: `products.tsx:607-621`, `:946-990`
  - Critério de pronto: `pedido_venda_numero` e `pedido_venda_vendedor` gravados em `module_data`
  - Confiança: 🟢 (verificação) / 🔴 (obrigatoriedade do envio, ver Lacunas)

- [ ] T-08, Implementar `validateStep` dos passos 1 e 2 (RN-12 a RN-14)
  - Origem no legado: `products.tsx:626-656`
  - Critério de pronto: mensagens de erro idênticas às do legado; não avança com item em edição aberto
  - Confiança: 🟢

- [ ] T-09, Implementar `handleSubmit`: revalidar passos, exigir `stock_snapshot` em `estoque`, subir fotos (falha só avisa), calcular título, bifurcar entre criar e editar
  - Origem no legado: `products.tsx:666-780`
  - Critério de pronto: RN-03, RN-07 e RN-16 atendidas
  - Confiança: 🟢

- [ ] T-10, Implementar `createProductRequisitionClient`: `INSERT` em `requisitions` com `module='M1'`, `status='GESTOR'`, `module_data` conforme `design.md` e `description` = itens concatenados por `" | "`
  - Origem no legado: `src/features/requisitions/client.ts:104-162`
  - Critério de pronto: linha criada com o formato de `module_data` do `design.md`; `ticket_number` gerado pela trigger
  - Confiança: 🟢

- [ ] T-11, Obter o número do ticket recém-criado sem depender de "a mais recente do solicitante" (melhoria): usar `INSERT ... RETURNING` (`.select().single()`)
  - Origem no legado: `client.ts:140-150` (comportamento a corrigir, não a copiar)
  - Critério de pronto: dois envios simultâneos nunca trocam o ticket exibido nem o das notificações
  - Confiança: 🟡 (correção proposta, fora do legado)

- [ ] T-12, Disparar `notifyVpClickClient({ stage: 'V1' })` e `notifyWhatsappClient({ stage: 'LIDER_CIENCIA' })` após criar, sem esperar, com `.catch(console.warn)`
  - Origem no legado: `products.tsx:785-805`
  - Critério de pronto: falha em qualquer um não desfaz a criação (RF-11)
  - Confiança: 🟢

- [ ] T-13, Implementar a server function `updateRequisition` (zod, service-role): incrementar `edition`, regra de reabertura para `ABERTO` (RN-17), sincronizar `requisition_items` por `product_code` quando reaberto, gravar `REQUISITION_EDITED`, devolver `resumedToQuotation`
  - Origem no legado: `src/features/requisitions/api.ts:12-125`
  - Critério de pronto: `GESTOR_REJECTED` mantém `REJEITADO`; `APPROVAL_REJECTED` e `QUOTATION_RETURNED_FOR_INFO` devolvem a `ABERTO`
  - Confiança: 🟢

- [ ] T-14, Em `updateRequisitionClient`, disparar WhatsApp `COMPRADOR_COTAR` quando `resumedToQuotation`
  - Origem no legado: `client.ts:19-34`
  - Critério de pronto: aviso enviado só quando o ticket voltou à Cotação
  - Confiança: 🟢

- [ ] T-15, Implementar o modo de edição: carregar a requisição, reidratar itens, `request_kind` (com o fallback de `revenda`, RN-19) e entrega; ordinal da edição no toast; redirecionar para `/logs`
  - Origem no legado: `products.tsx:260-340`, `:719-761`
  - Critério de pronto: o ticket editado mostra "2ª Edição" e `edition` sobe em 1
  - Confiança: 🟡 (leitura parcial do trecho de carga)

- [ ] T-16, Implementar "Duplicar": reaproveitar os dados e zerar `stock_snapshot`
  - Origem no legado: `products.tsx:314-330`, `:670`
  - Critério de pronto: em `estoque`, o envio sem revalidar é bloqueado (RN-07)
  - Confiança: 🟡

- [ ] T-17, Persistir rascunho do wizard em `sessionStorage` (`vpreq_m1_v2`), sem arquivos; restaurar ao reabrir; limpar em `resetForm`
  - Origem no legado: `products.tsx:117`, `:211-250`, `:363-394`, `:430`
  - Critério de pronto: recarregar a aba restaura itens, tipo e pedido verificado; fotos não restauram
  - Confiança: 🟢

- [ ] T-18, Implementar `listProductRequisitionsClient` e a tabela da rota (ticket, título, solicitante, urgência, status, data em pt-BR)
  - Origem no legado: `client.ts:85-101`
  - Critério de pronto: lista as M1 do usuário com as colunas acima
  - Confiança: 🟢

- [ ] T-19, Adicionar o bloco dedicado de M1 no PDF (`buildHtml`) para todos os campos de `module_data` (itens, `request_kind`, entrega, pedido de venda)
  - Origem no legado: `src/features/pdf/template.ts` (bloco M1)
  - Critério de pronto: nenhum campo de M1 sai como `—` por falta de bloco (ver CLAUDE.md do repositório)
  - Confiança: 🟡 (bloco do PDF fica na unit `pdf`)

## Tarefas de Teste

- [ ] TT-01, Happy path de `consumo` com 1 item: cria M1 `GESTOR`, título = nome do produto, toast com o ticket
  - Referência: `requirements.md`, cenário "Criar requisição de consumo com 1 item"
- [ ] TT-02, Happy path de `estoque` com quantidade acima do que falta para o mínimo é aceito
  - Existente: `src/routes/__tests__/m1-products.test.tsx:246`
- [ ] TT-03, `estoque` com mínimo 0 no Omie permite adicionar item
  - Existente: `m1-products.test.tsx:199`
- [ ] TT-04, Triagem de tipo abre antes dos campos de item e, após a escolha, o item pode ser adicionado
  - Existente: `m1-products.test.tsx:168`, `:179`
- [ ] TT-05, Limites de campo: nome 1 a 200, descrição até 1000, justificativa 10 a 500
  - Existente: `m1-products.test.tsx:289-296` 🟡 (testes de constantes; verificar se exercitam a UI)
- [ ] TT-06, Duplicar `estoque` sem revalidar é bloqueado (RN-07). **Sem teste identificado.**
- [ ] TT-07, Falha de upload de foto não bloqueia o envio (RN-16). **Sem teste identificado.**
- [ ] TT-08, `updateRequisition`: três casos de reabertura (`GESTOR_REJECTED`, `APPROVAL_REJECTED`, `QUOTATION_RETURNED_FOR_INFO`) e sincronização por `product_code`. **Sem teste identificado.**
- [ ] TT-09, Falha nas notificações não desfaz a criação (RF-11)
- [ ] TT-10, Dois envios simultâneos não trocam o ticket exibido (depende de T-11)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Tickets antigos podem ter só `module_data.revenda` (booleano), sem `request_kind`. Manter o fallback de leitura (RN-19) ou migrar para `request_kind`
  - Origem no legado: `products.tsx:335-336`
  - Confiança: 🟢
- [ ] TM-02, Tickets M1 antigos podem não ter `module_data.items[]` (formato de item único). Verificar o formato legado na Cotação (`m1MultiItens`)
  - Origem no legado: `quotations/client.ts` (`m1MultiItens`)
  - Confiança: 🔴 (não inspecionado)

## Ordem Sugerida

1. T-02, T-01, T-10: tipos, rota e criação mínima. Dão o caminho ponta a ponta mais curto.
2. T-03, T-04, T-08, T-09: triagem, item, validações e envio.
3. T-05, T-06, T-07: integrações Omie. Dependem dos clients da unit `estoque-omie`.
4. T-12, T-17, T-18: notificações, rascunho e listagem.
5. T-13, T-14, T-15, T-16: edição e duplicação. T-13 precisa de `audit_logs` e de `requisition_items` prontos.
6. T-11 e T-19 por último: T-11 é melhoria e T-19 depende da unit `pdf`.

Bloqueios: T-06 e T-07 exigem os clients Omie. T-13 e T-14 exigem a unit `whatsapp-sla-links-rapidos`. A sincronização de itens da Cotação (unit `cotacao`) é necessária para que a quantidade editada chegue ao fluxo.

## Lacunas Pendentes (🔴)

1. **Autorização da edição:** `updateRequisition` não valida token nem dono. Decidir se a reimplementação deve exigir sessão e papel no servidor (como `deleteRequisition`).
2. **Pedido de venda obrigatório em `revenda`:** definir se o envio deve ser bloqueado sem pedido verificado. O legado parece não bloquear.
3. **Limite de 5 links de referência:** confirmar se é regra de negócio e onde aplicar.
4. **Item sem `product_code` na edição:** definir como a quantidade editada chega à cotação, já que o legado só atualiza por código.
5. **Auditoria de criação:** confirmar se existe `audit_logs` de criação (trigger) e qual `action`.
6. **Formato legado de `module_data` em M1** (TM-02).
7. **Fuso de `desired_date`:** decidir se a data limite deve ser gravada em horário local.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token em `createProductRequisition`/`listProductRequisitions` e token + dono/papel em `updateRequisition` (hoje permite editar ticket alheio e de qualquer status).
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
