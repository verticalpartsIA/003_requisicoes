# gestor-departamento, Tarefas de Implementação

> Sequência executável para reimplementar a unit Gestor de Departamento (etapa `GESTOR`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `requisitions` (com `status`, `approver_id`, `requester_department`, `requester_profile_id`, `module_data`), `department_managers`, `profiles` (com `approver_id`), `user_roles`, `audit_logs`
- [ ] Valor `GESTOR` no enum `requisition_status` (migração ausente em `database/`, lacuna L1 do `code-analysis.md`)
- [ ] Gatilho `stamp_requisition_approver` carimbando `requisitions.approver_id` na criação e gatilho `audit_logs_set_actor` (unit `administracao`, migrações `016` e `002`)
- [ ] `verifyAccessToken` (`lib/server-auth`), `getAccessToken` (`lib/auth-token-client`), `supabaseRest` com chave de serviço (que lança em resposta não OK)
- [ ] Clients de notificação `notifyVpClickClient` e `notifyWhatsappClient` com os estágios `GESTOR_APPROVED`, `GESTOR_REJECTED`, `COMPRADOR_COTAR`, `REQUISITANTE_CIENCIA_OK`, `REQUISITANTE_REPROVADO_GESTOR`
- [ ] Contexto `useAuth` (`user`, `profile`, `hasRole`), `AccessGuard`, rota `/approval` com `deepLinkReq` (`?req=`)
- [ ] Componentes de UI: `Card`, `Badge`, `Button`, `Dialog`, `Textarea`, `Label`, `excelTable`; `lucide-react`; `sonner`
- [ ] Variáveis de ambiente `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` definidas

## Tarefas

### Banco

- [ ] T-01, Garantir que toda requisição nasce em `GESTOR` e recebe `approver_id` do aprovador designado do solicitante
  - Origem no legado: `database/016:21-54` (gatilho), rotas dos módulos (status inicial)
  - Critério de pronto: requisição nova de colaborador com aprovador sai com `approver_id` preenchido; sem aprovador sai nulo
  - Confiança: 🟢

- [ ] T-02, Enum `requisition_status` com `GESTOR`, `ABERTO` e `REJEITADO` (criar a migração que falta no repositório)
  - Origem no legado: ausente em `database/` (lacuna L1); uso em `api.ts:102`, `:253`, `:291`
  - Critério de pronto: o banco recém-criado aceita os três valores sem ajuste manual
  - Confiança: 🔴

### Servidor

- [ ] T-03, `assertIsAdmin(userId)`: `user_roles` com `role=eq.admin`, `limit=1`; lança "Apenas administradores podem ver esta lista."
  - Origem no legado: `src/features/gestor/api.ts:54-61`
  - Critério de pronto: usuário sem `admin` é recusado antes de qualquer leitura de pendências
  - Confiança: 🟢

- [ ] T-04, `getManagerScope` (`POST`, `accessToken`): departamentos em `department_managers` e existência de `profiles.approver_id = usuário` (`limit 1`), em paralelo
  - Origem no legado: `api.ts:63-81`
  - Critério de pronto: devolve `{ departments, isApproverOfSomeone }`; gestor de dois departamentos traz os dois
  - Confiança: 🟢

- [ ] T-05, `listGestorQueue` (`POST`): filtro `or` (`approver_id` = usuário, ou `approver_id` nulo e departamento entre os gerenciados), `status=eq.GESTOR`, `created_at` crescente; para M1 mapear `module_data.items` em `items`; departamento vazio vira "—"; data em `pt-BR`
  - Origem no legado: `api.ts:83-127`
  - Critério de pronto: requisição com aprovador designado diferente não aparece para o gestor do departamento; sem departamento gerenciado, só entra o primeiro critério
  - Confiança: 🟢

- [ ] T-06, `listAllGestorPending` (`POST`, só `admin`): todas as requisições em `GESTOR`, todas as designações, nomes por `profiles` (`full_name`, senão e-mail, senão "—"); `pendingManagerNames` do aprovador designado, ou dos gestores do mesmo texto de departamento, ou "Nenhum gestor designado"
  - Origem no legado: `api.ts:129-200`
  - Critério de pronto: requisição sem aprovador nem gestor mostra "Nenhum gestor designado"
  - Confiança: 🟢

- [ ] T-07, `assertCanDecide(managerId, requisitionId)`: existe ("Requisição não encontrada."), está em `GESTOR` ("Esta requisição não está mais aguardando ciência do gestor."), depois aprovador designado, `admin`, ou (sem designado, com departamento) gestor do departamento por igualdade exata; senão "Apenas o aprovador designado deste colaborador pode decidir esta requisição."
  - Origem no legado: `api.ts:202-235`
  - Critério de pronto: gestor do departamento é recusado quando há aprovador designado; `admin` é aceito sempre
  - Confiança: 🟢

- [ ] T-08, `gestorApprove` (`POST`; `requisitionId` UUID, `accessToken`, `gestorName`, `notes` até 500): `assertCanDecide`, `PATCH` do status para `ABERTO` (`Prefer: return=minimal`) e `INSERT` em `audit_logs` (`GESTOR_APPROVED`, `old_status = GESTOR`, `new_status = ABERTO`, `actor_name`, `details.notes`)
  - Origem no legado: `api.ts:237-273`
  - Critério de pronto: status vira `ABERTO` e há uma linha de auditoria com as observações
  - Confiança: 🟢

- [ ] T-09, `gestorReject` (`POST`; `reason` de 1 a 500): `assertCanDecide`, `PATCH` para `REJEITADO` e `INSERT` em `audit_logs` (`GESTOR_REJECTED`, `details.reason`)
  - Origem no legado: `api.ts:275-311`
  - Critério de pronto: motivo vazio é recusado pela validação; status vira `REJEITADO`
  - Confiança: 🟢

### Adaptador do navegador

- [ ] T-10, `client.ts`: `getManagerScopeClient`, `listGestorQueueClient`, `listAllGestorPendingClient`, `gestorApproveClient(id, nome, notas?)` e `gestorRejectClient(id, nome, motivo)`, cada uma com `getAccessToken()` e exportando os tipos `GestorQueueItem`, `GestorPendingItem`, `GestorScope`
  - Origem no legado: `src/features/gestor/client.ts:1-44`
  - Critério de pronto: sem sessão lança "Sessão expirada. Faça login novamente."; o token vai no corpo, não na URL
  - Confiança: 🟢

### Tela (`/approval`)

- [ ] T-11, Escopo e acesso: chamar `getManagerScopeClient` ao ter usuário; `isGestor = departamentos > 0 || isApproverOfSomeone`; `canAccess = admin || aprovador || isGestor`; sem acesso, `AccessGuard`
  - Origem no legado: `src/routes/approval.tsx:764-774`, `:1085-1091`
  - Critério de pronto: usuário só gestor abre `/approval` e vê só a seção do gestor
  - Confiança: 🟢

- [ ] T-12, Montagem da página: `AguardandoGestorSection` só para `admin`, `GestorSection` só para `isGestor`, separadores entre seções, `gestorName` = `profile.full_name`, senão e-mail, senão "Gestor"
  - Origem no legado: `approval.tsx:1093-1135`
  - Critério de pronto: `admin` que também é gestor vê as duas seções
  - Confiança: 🟢

- [ ] T-13, `GestorSection`: carga da fila ao ter usuário, cartão por requisição (ticket, título, módulo, solicitante, departamento, data) com "Analisar", estado vazio "Nenhuma requisição aguardando sua ciência."; só aparece depois de carregar
  - Origem no legado: `approval.tsx:134-158`, `:260-316`
  - Critério de pronto: fila vazia mostra o cartão de estado vazio
  - Confiança: 🟢

- [ ] T-14, Link do WhatsApp (`?req=`): depois da carga, abrir o diálogo da requisição da fila (uma vez, via `ref`) e informar `onDeepLinkChecked(achou)`
  - Origem no legado: `approval.tsx:160-171`, `:812-817`
  - Critério de pronto: `/approval?req=<id>` de requisição da fila abre o diálogo sem clique
  - Confiança: 🟢

- [ ] T-15, Diálogo de ciência: título "Gestor — <ticket>", justificativa do solicitante, tabela de itens (produto com código e quantidade, só quando há `items`), campo "Observações / Justificativa de reprovação", botões "Cancelar", "Reprovar", "Dar Ciência"
  - Origem no legado: `approval.tsx:318-405`
  - Critério de pronto: M1 mostra os itens; outros módulos não mostram tabela
  - Confiança: 🟢

- [ ] T-16, `handleApprove`: `isSaving`, chamar `gestorApproveClient`, `toast.success("Ciência confirmada — requisição encaminhada para cotação.")`, avisos sem esperar (VP Click `GESTOR_APPROVED`; WhatsApp `COMPRADOR_COTAR` e `REQUISITANTE_CIENCIA_OK` com `requesterId`), fechar, zerar observações, recarregar; erro em `toast.error`
  - Origem no legado: `approval.tsx:179-219`
  - Critério de pronto: falha de aviso não impede o sucesso; o item sai da fila
  - Confiança: 🟢

- [ ] T-17, `handleReject`: recusar observações em branco com "Informe uma justificativa para reprovar."; chamar `gestorRejectClient`; avisos VP Click `GESTOR_REJECTED` e WhatsApp `REQUISITANTE_REPROVADO_GESTOR` com `rejectionReason`; `toast.success("Requisição reprovada.")`
  - Origem no legado: `approval.tsx:221-256`
  - Critério de pronto: sem motivo nada é gravado; com motivo o solicitante é avisado
  - Confiança: 🟢

- [ ] T-18, `AguardandoGestorSection`: lista de pendências do sistema com "Falta aprovação: Gestor <nomes>", estado vazio "Nenhuma requisição travada aguardando gestor.", diálogo com título "<ticket> — falta ciência de <nomes>", mesmas decisões e avisos da T-16 e T-17; recarrega só esta lista
  - Origem no legado: `approval.tsx:410-570`
  - Critério de pronto: `admin` aprova uma pendente e ela some da lista
  - Confiança: 🟢

- [ ] T-19, Cópias da regra de quem avisa: `resolveLiderUserIds` (WhatsApp) e `resolveGestorUserIds` (VP Click): aprovador designado do solicitante, senão gestores do departamento, senão ninguém
  - Origem no legado: `src/features/whatsapp/server.ts:141-160`, `src/features/vpclick/server.ts:157-172`
  - Critério de pronto: com aprovador designado só ele é avisado; sem ele, todos os gestores do departamento
  - Confiança: 🟡 (lido por trecho; units `whatsapp-sla-links-rapidos` e `vpclick`)

### Testes

- [ ] T-20, Testes de `assertCanDecide` com `supabaseRest` simulado: requisição inexistente, fora de `GESTOR`, aprovador designado, `admin`, gestor com e sem designado, usuário sem vínculo
  - Origem no legado: não existe (lacuna 11)
  - Critério de pronto: cada ramo do fluxograma do `design.md` verificado
  - Confiança: 🔴

- [ ] T-21, Testes de `gestorApprove` e `gestorReject`: validação (UUID, 500 caracteres, motivo vazio), ordem das escritas, conteúdo da auditoria, erro do banco repassado
  - Origem no legado: não existe
  - Critério de pronto: cenários "Aprovador designado dá ciência" e "Reprovar com justificativa" do `requirements.md` passam
  - Confiança: 🔴

- [ ] T-22, Testes de `listGestorQueue` e `listAllGestorPending`: montagem do filtro `or` (com e sem departamentos), itens do M1, "Nenhum gestor designado", acesso só do `admin`
  - Origem no legado: não existe
  - Critério de pronto: cenários "Departamento escrito de outro jeito" e "Visão de admin" passam
  - Confiança: 🔴

- [ ] T-23, Testes de `GestorSection` e `AguardandoGestorSection` com Testing Library: estado vazio, link `?req=`, motivo obrigatório, avisos disparados, recarga
  - Origem no legado: não existe
  - Critério de pronto: os cenários Gherkin de tela passam
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-24 **(correção)**, Tornar a decisão atômica e protegida contra corrida: função SQL que, numa transação, atualize `requisitions` com `WHERE id = ... AND status = 'GESTOR'`, confira a linha afetada e grave a auditoria
  - Origem no legado: `api.ts:250-270` (lacuna 1, RN-25 a RN-27)
  - Critério de pronto: duas decisões simultâneas resultam em uma só mudança e uma só auditoria; falha da auditoria desfaz o status
  - Confiança: 🔴

- [ ] T-25 **(correção)**, Gravar o ator pelo token: enviar `actor_id` (id verificado) e ignorar `gestorName` do navegador, ou derivar o nome de `profiles` no servidor
  - Origem no legado: `api.ts:242`, `:259-269`; `002:126-143` (lacuna 3, RN-29)
  - Critério de pronto: `audit_logs.actor_id` preenchido; o nome não pode ser forjado pelo corpo da chamada
  - Confiança: 🔴

- [ ] T-26 **(correção)**, Impedir que o solicitante decida a própria requisição (comparar `requester_profile_id` com o decisor), com exceção definida para o `admin`, se houver
  - Origem no legado: `api.ts:204-235` (lacuna 2, RN-05)
  - Critério de pronto: aprovador designado de si mesmo recebe recusa clara
  - Confiança: 🔴

- [ ] T-27 **(correção)**, Tratar erros de carga: `catch` na fila e na visão de admin com aviso e botão de tentar de novo; falha do escopo não deve esconder a seção sem aviso; recarregar a lista também quando a decisão falha por já ter sido tomada
  - Origem no legado: `approval.tsx:151-156`, `:424-428`, `:766-770` (lacuna 7)
  - Critério de pronto: falha de rede mostra aviso; lista atualiza depois de "não está mais aguardando"
  - Confiança: 🟡

- [ ] T-28 **(melhoria)**, Unificar a regra de quem decide e de quem avisar num só módulo compartilhado (servidor), incluindo o `admin` nos avisos de pendência
  - Origem no legado: `api.ts:204-235`, `whatsapp/server.ts:141-160`, `vpclick/server.ts:157-172` (lacuna 6, RN-06)
  - Critério de pronto: uma única função usada pelas três; teste cobre os três casos
  - Confiança: 🔴

- [ ] T-29 **(melhoria)**, Casar departamento por chave estável (ou normalizar acento, caixa e aspas) na fila, na verificação e na visão de admin; avisar quando não houver aprovador nem gestor para o departamento
  - Origem no legado: `api.ts:96`, `:178`, `:229` (lacuna 4, RN-11)
  - Critério de pronto: "Logistica" e "Logística" encontram o mesmo gestor; requisição órfã gera alerta
  - Confiança: 🔴

- [ ] T-30 **(melhoria)**, Disparar os avisos pós-decisão no servidor (junto da decisão ou por fila), com reenvio em caso de falha
  - Origem no legado: `approval.tsx:182-254` (lacuna 8, RN-20)
  - Critério de pronto: fechar a aba depois da decisão não perde os avisos
  - Confiança: 🔴

- [ ] T-31 **(melhoria)**, Definir o destino da reprovação do gestor: permitir correção e reenvio como nas outras reprovações, ou manter definitiva e dizer isso ao solicitante
  - Origem no legado: RN-24 (lacuna 9)
  - Critério de pronto: regra decidida e coberta por teste
  - Confiança: 🔴

- [ ] T-32 **(melhoria)**, Aparar o motivo antes de enviar; paginar as listas; formatar a data com fuso fixo (`America/Sao_Paulo`); extrair `assertIsAdmin` para um módulo comum
  - Origem no legado: `approval.tsx:228`, `api.ts:101`, `:119`, `:54-61`
  - Critério de pronto: motivo gravado sem espaços nas pontas; listas não crescem sem limite; mesma data em qualquer fuso do servidor
  - Confiança: 🟡

## Ordem sugerida

1. Banco: T-01 e T-02.
2. Servidor: T-03 a T-09 (T-07 antes de T-08 e T-09).
3. Adaptador do navegador: T-10.
4. Tela: T-11 a T-18, depois T-19 (depende das units de notificação).
5. Testes: T-20 a T-23.
6. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-24 a T-32 (T-24 e T-25 mexem na mesma gravação e devem ir juntas).

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1: decisão sem trava nem transação | T-08, T-09, T-24 |
| 2: segregação de funções | T-07, T-26 |
| 3: autoria da decisão | T-08, T-09, T-25 |
| 4: departamento por texto | T-05, T-06, T-07, T-29 |
| 5: aprovador ausente ou inativo | T-06, T-29 |
| 6: regra em três cópias | T-19, T-28 |
| 7: erros de carga engolidos | T-11, T-13, T-18, T-27 |
| 8: avisos só pela tela | T-16, T-17, T-30 |
| 9: reprovação definitiva | T-09, T-31 |
| 10: sem paginação | T-05, T-06, T-32 |

## Lacunas Pendentes (🔴)

- Migração do valor `GESTOR` no enum `requisition_status` ausente do repositório (L1).
- Estado real das políticas e do enum em produção (ADR-016).
- Regra desejada para aprovador inativo ou sem WhatsApp, e para departamento sem gestor.
