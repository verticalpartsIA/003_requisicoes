# administracao, Tarefas de Implementação

> Sequência executável para reimplementar a unit Administração (`/admin`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `profiles` (com `approver_id`, `active`, `whatsapp_number`), `user_roles` (`approval_tier` de 1 a 3), `settings` (`key` única, `value`, `updated_at`), `department_managers` (`UNIQUE (department, manager_user_id)`)
- [ ] Papéis da aplicação (os sete de `AppRole`) e a RLS de papéis (unit `autenticacao-e-papeis`)
- [ ] `verifyAccessToken` (`lib/server-auth`), `getAccessToken` (`lib/auth-token-client`), `supabaseRest` e `getSupabaseEnv` (chave de serviço)
- [ ] Contexto `useAuth` (`hasRole`, `isLoading`, `user`)
- [ ] Componentes de UI: `Card`, `Button`, `Input`, `Label`, `Tabs`, `Select`, `DropdownMenu`, `Sheet`, `Dialog`, `Separator`; `lucide-react`; `sonner`
- [ ] Variáveis de ambiente `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` definidas (a falta derruba o servidor, ver `deploy-e-build`)

## Tarefas

### Banco

- [ ] T-01, `profiles.approver_id` (referência a `profiles`, `ON DELETE SET NULL`) e `profiles.active` (`boolean not null default true`)
  - Origem no legado: `database/016_collaborator_approver.sql:10`
  - Critério de pronto: excluir o aprovador deixa `approver_id` nulo nos colaboradores; perfis novos nascem ativos
  - Confiança: 🟢

- [ ] T-02, `profiles.whatsapp_number` (texto só com dígitos)
  - Origem no legado: `database/026_profiles_whatsapp_number.sql`
  - Critério de pronto: coluna existe, aceita nulo
  - Confiança: 🟢

- [ ] T-03, Tabela `settings` com políticas (`SELECT` para autenticado; escrita só `admin`) e padrões `tier1_max = 1500`, `tier2_max = 3500`
  - Origem no legado: `database/004_user_roles_tier_settings.sql:9-47`
  - Critério de pronto: não admin não grava; sem as chaves a leitura cai nos padrões
  - Confiança: 🟢

- [ ] T-04, Tabela `department_managers` (`manager_user_id` com `ON DELETE CASCADE`, `UNIQUE (department, manager_user_id)`) e políticas `admin_all_dept_managers` e `manager_read_own`
  - Origem no legado: `database/010_department_managers.sql:3-16`
  - Critério de pronto: designar o mesmo gestor duas vezes é recusado; o gestor lê só as próprias linhas
  - Confiança: 🟢

- [ ] T-05, Políticas de `user_roles` (`SELECT` o próprio ou `admin`; escrita só `admin`) e de `profiles` (`SELECT`/`UPDATE` o próprio ou `admin`)
  - Origem no legado: `database/002:164-200`
  - Critério de pronto: comprador não concede papel; usuário comum não altera o perfil de outro
  - Confiança: 🟢

- [ ] T-06, Gatilho `stamp_requisition_approver` (`BEFORE INSERT`, `SECURITY DEFINER`): preenche `requisitions.approver_id` se nulo, buscando o perfil por `requester_profile_id` ou e-mail em minúsculas, preferindo o `id`; preenchimento retroativo único das requisições em `GESTOR`
  - Origem no legado: `database/016:21-54`
  - Critério de pronto: requisição nova de colaborador com aprovador sai carimbada; trocar o aprovador depois não muda as já criadas
  - Confiança: 🟢

### Funções puras

- [ ] T-07, `DEFAULT_TIER_THRESHOLDS`, `getApprovalLevelForValue` (`<=` tier1 → 1; `<=` tier2 → 2; senão 3) e `approvalLevelLabels(limites)` (2ª faixa começa em `tier1_max + 0,01`)
  - Origem no legado: `src/lib/approval.ts:5-42`
  - Critério de pronto: 1500 vale nível 1; 1500,01 vale nível 2; 3500 vale nível 2; 3500,01 vale nível 3
  - Confiança: 🟢

- [ ] T-08, Rótulos fixos `APPROVAL_LEVEL_LABELS` e `APPROVAL_LEVEL_SHORT_LABELS` (mantidos por compatibilidade, com 1.500 e 3.500 escritos)
  - Origem no legado: `src/lib/approval.ts`
  - Critério de pronto: telas que ainda os usam continuam iguais (ver T-35)
  - Confiança: 🟡

### Cliente de dados (navegador, sob RLS)

- [ ] T-09, `listUsersWithRoles`: `SELECT` de `profiles` por `full_name` e de `user_roles`, unidos em memória; `active` é `true` salvo `false`
  - Origem no legado: `src/features/admin/api.ts:22-51`
  - Critério de pronto: usuário com dois papéis traz os dois com suas alçadas; perfil sem papel traz lista vazia
  - Confiança: 🟢

- [ ] T-10, `addUserRole` (envia `approval_tier` só se não nulo), `removeUserRole` e `updateApprovalTier` (`UPDATE` onde `role = aprovador`)
  - Origem no legado: `api.ts:55-86`
  - Critério de pronto: adicionar `aprovador` deixa alçada nula; `updateApprovalTier` em quem não é aprovador não dá erro e não altera nada
  - Confiança: 🟢

- [ ] T-11, `getTierThresholds` (`Number(value)`, padrões 1500 e 3500) e `saveTierThresholds` (`upsert` das duas chaves, `onConflict: "key"`, com `updated_at`)
  - Origem no legado: `api.ts:90-116`
  - Critério de pronto: chaves ausentes devolvem os padrões; salvar duas vezes não duplica linhas
  - Confiança: 🟢

- [ ] T-12, `setUserWhatsapp` (remove não dígitos; vazio vira `null`) e `setUserApprover` (aceita `null`)
  - Origem no legado: `api.ts:130-147`
  - Critério de pronto: "+55 (11) 99999-9999" grava `5511999999999`; "Remover aprovador" grava `null`
  - Confiança: 🟢

- [ ] T-13, `setUserDepartmentClient` (`trim`, vazio vira `null`), `listDeptManagersClient` (ordem por `department`), `addDeptManagerClient` (`trim`) e `removeDeptManagerClient`
  - Origem no legado: `src/features/admin/client.ts:139-167`
  - Critério de pronto: " Logística " grava "Logística"; remover apaga só a linha pelo `id`
  - Confiança: 🟢

- [ ] T-14, `getAccessToken`: lê a sessão do navegador; sem token lança "Sessão expirada. Faça login novamente."
  - Origem no legado: `src/lib/auth-token-client.ts`
  - Critério de pronto: sem sessão, a server function nem é chamada
  - Confiança: 🟢

### Server functions (chave de serviço)

- [ ] T-15, `assertIsAdmin(userId)` (lê `user_roles` com `role=eq.admin`, `limit=1`; lança "Apenas administradores podem executar esta ação.") e `authAdminRequest` (API de administração do Auth; erro lança o texto da resposta ou "Auth admin respondeu com status N.")
  - Origem no legado: `src/features/admin/server.ts:7-32`
  - Critério de pronto: chamador sem `admin` é recusado antes de qualquer escrita
  - Confiança: 🟢

- [ ] T-16, `setUserActive` (`POST`, entrada `accessToken`, `targetUserId` UUID, `active`): valida token e `admin`; recusa inativar a si mesmo ("Você não pode inativar a própria conta."); `PUT /auth/v1/admin/users/<id>` com `ban_duration` `"87600h"` ou `"none"`; depois `PATCH profiles.active`
  - Origem no legado: `server.ts:34-61`
  - Critério de pronto: inativar bloqueia o login e marca `active = false`; reativar faz o inverso
  - Confiança: 🟢

- [ ] T-17, `deleteUserAccount` (`POST`): valida token e `admin`; recusa a própria conta ("Você não pode excluir a própria conta."); limpa `approver_id` que aponta ao alvo; apaga `department_managers` do alvo; `DELETE` no Auth (cascata em perfil e papéis)
  - Origem no legado: `server.ts:63-92`
  - Critério de pronto: as requisições do usuário permanecem com `requester_name`; os links rápidos dele somem
  - Confiança: 🟢

### Tela

- [ ] T-18, Rota `/admin` com título "Admin — VPRequisições", duas abas e verificação de `admin` dentro do componente: carregando mostra indicador; sem papel mostra `toast.error("Acesso restrito ao administrador.")` e vai a `/`
  - Origem no legado: `src/routes/admin.tsx:83-190`
  - Critério de pronto: não admin é levado a `/`; o item do menu só aparece para `admin`
  - Confiança: 🟢

- [ ] T-19, `UsersTab`: carga paralela de `listUsersWithRoles` e `listDeptManagersClient`, mapa `editingDept`, erro em `toast.error`, botão "Atualizar"
  - Origem no legado: `admin.tsx:192-231`
  - Critério de pronto: recarregar reflete o banco; falha mantém as listas anteriores
  - Confiança: 🟢

- [ ] T-20, Busca (nome, e-mail, departamento), filtro de papel (sete) e de situação, contador "N de M usuário(s)", mensagem "Nenhum usuário encontrado com os filtros atuais."
  - Origem no legado: `admin.tsx:394-407`, `:497-499`
  - Critério de pronto: papel `comprador` com situação "ativos" mostra só compradores ativos
  - Confiança: 🟢

- [ ] T-21, Visão "Tabela" (Usuário, Papéis, Alçada, Aprovador, Departamento, Situação, Ações) com alerta âmbar "—" para dado faltante
  - Origem no legado: `admin.tsx:410-414`, `:751-771`
  - Critério de pronto: aprovador sem alçada mostra "—"; usuário sem aprovador ou departamento também
  - Confiança: 🟢

- [ ] T-22, Visão "Por Departamento": um cartão por departamento em ordem `pt-BR`, "Sem departamento" por último, gestores ou "Nenhum designado"; comparação exata do texto; "Usuário removido" e "Sem nome" como reserva
  - Origem no legado: `admin.tsx:419-431`, `:541-575`
  - Critério de pronto: "Logistica" e "Logística" aparecem em cartões separados
  - Confiança: 🟢

- [ ] T-23, Menu "Ações" (`UserRow`): "Ver detalhes", "Inativar" ou "Reativar" e "Excluir"; os dois últimos desabilitados para o próprio usuário
  - Origem no legado: `admin.tsx:783-821`
  - Critério de pronto: o admin logado não consegue inativar nem excluir a si mesmo pela tela
  - Confiança: 🟢

- [ ] T-24, Painel lateral de detalhe (`Sheet`, `UserDetailContent`, um usuário por vez): papéis (adicionar entre os que faltam, retirar sem confirmação), menu de alçada ("1ª, 2ª, 3ª Alçada" e "Remover alçada", só com o papel `aprovador`), cada ação atualiza o estado local com `patchUser` e mostra `toast.success`
  - Origem no legado: `admin.tsx:239-311`, `:605-629`, `:864-971`
  - Critério de pronto: escolher "2ª Alçada" mostra "Alçada 2 atribuída."; falha não altera o estado local
  - Confiança: 🟢

- [ ] T-25, Aprovador designado: menu com todos os usuários como candidatos, "Remover aprovador"; departamento (campo com `datalist` de `knownDepartments`, botão "Salvar" só se mudou); WhatsApp (botão "Salvar" só se mudou, ajuda `5511999999999`)
  - Origem no legado: `admin.tsx:868-884`, `:988-1049`
  - Critério de pronto: "Salvar" some quando o texto volta ao valor gravado
  - Confiança: 🟢

- [ ] T-26, Gestor de departamento: menu com departamentos conhecidos que o usuário ainda não gerencia, "Designar" (recarrega sem indicador), remover (estado local); sem escolha mostra "Informe o nome do departamento."
  - Origem no legado: `admin.tsx:357-381`, `:1062-1114`
  - Critério de pronto: designar mostra 'Usuário designado como gestor de "<departamento>".'
  - Confiança: 🟢

- [ ] T-27, Inativar e reativar: `window.confirm` só ao inativar; chama `setUserActive` com o token; em sucesso `patchUser(active)` e `toast.success` ("Usuário inativado. O login foi bloqueado.")
  - Origem no legado: `admin.tsx:313-333`
  - Critério de pronto: reativar não pede confirmação
  - Confiança: 🟢

- [ ] T-28, Excluir: diálogo com o nome e aviso de irreversível, botão "Excluir Definitivamente", `deleting` impede cancelar durante a chamada; em sucesso remove usuário e gestores do estado local
  - Origem no legado: `admin.tsx:335-355`, `:632-675`
  - Critério de pronto: o usuário some da lista sem recarregar
  - Confiança: 🟢

- [ ] T-29, `TiersTab`: limites iniciais 1500 e 3500, carga ao montar, cartões das três faixas recalculados a cada digitação, campos com `min=1` e `step=0,01`, validação (`tier1_max > 0`, `tier2_max > tier1_max`) com a mensagem "O limite da 2ª alçada deve ser maior que o da 1ª.", sucesso "Alçadas atualizadas com sucesso.", aviso fixo sobre ter aprovador em cada alçada
  - Origem no legado: `admin.tsx:1120-1241`
  - Critério de pronto: limites 3000 e 2000 são recusados; 1500 e 3500 gravam as duas chaves
  - Confiança: 🟢

### Testes

- [ ] T-30, Testes de `getApprovalLevelForValue` e `approvalLevelLabels` (limites exatos, valores logo acima, limites personalizados)
  - Origem no legado: não existe (lacuna 20)
  - Critério de pronto: cobre as fronteiras 1500, 1500,01, 3500 e 3500,01
  - Confiança: 🔴

- [ ] T-31, Testes das funções de dados com `supabaseBrowser` simulado: limpeza do WhatsApp, `trim` do departamento, `onConflict: "key"`, `approval_tier` omitido ao adicionar
  - Origem no legado: não existe
  - Critério de pronto: cada ramo das T-09 a T-13 verificado
  - Confiança: 🔴

- [ ] T-32, Testes de `setUserActive` e `deleteUserAccount` com `fetch` simulado: recusa do próprio usuário, chamador sem `admin`, ordem das chamadas (Auth antes do perfil na inativação; limpeza antes do Auth na exclusão), erro do Auth repassado
  - Origem no legado: não existe
  - Critério de pronto: cenários de inativar e excluir do `requirements.md` passam
  - Confiança: 🔴

- [ ] T-33, Testes da rota `/admin` com Testing Library: acesso negado, filtros, concessão de papel, alçada, designação de gestor, limites inválidos
  - Origem no legado: não existe
  - Critério de pronto: os cenários Gherkin do `requirements.md` passam
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-34 **(correção)**, Levar à tela viva as três proteções de `saveAdminUserRolesClient`: não retirar o próprio papel `admin`, exigir ao menos um papel, exigir alçada para aprovador; e atualizar o contexto do próprio admin depois de mudar os próprios papéis
  - Origem no legado: `client.ts:70-127` (código morto), `admin.tsx:914-920`
  - Critério de pronto: o admin não consegue se rebaixar; um usuário não fica sem papéis
  - Confiança: 🔴

- [ ] T-35 **(correção)**, Trocar os usos de `APPROVAL_LEVEL_LABELS` e `APPROVAL_LEVEL_SHORT_LABELS` por `approvalLevelLabels(limites)`, depois de mapear onde são usados, e unificar os dois tipos `TierThresholds`
  - Origem no legado: `src/lib/approval.ts`, `api.ts:15-18`
  - Critério de pronto: nenhum rótulo mostra 1.500 ou 3.500 fixos quando os limites mudaram
  - Confiança: 🟡

- [ ] T-36 **(correção)**, Na aba de limites, tratar a falha de leitura: não mostrar 1500 e 3500 como reais nem permitir salvá-los até a leitura dar certo; rejeitar `NaN` na leitura e no banco (restrição em `settings.value`)
  - Origem no legado: `admin.tsx:1121-1150`, `api.ts:90-103`
  - Critério de pronto: leitura com erro desabilita "Salvar alterações" e mostra aviso
  - Confiança: 🟡

- [ ] T-37 **(correção)**, Tornar inativar atômico ou compensável (refazer o `PATCH` se falhar, ou gravar primeiro o perfil e reverter se o bloqueio falhar) e revogar as sessões abertas do usuário
  - Origem no legado: `server.ts:49-58`, RN-26, RN-27
  - Critério de pronto: falha na segunda escrita não deixa `active = true` com login bloqueado
  - Confiança: 🔴

- [ ] T-38 **(correção)**, Tratar a falha da exclusão por `omie_purchase_orders.created_by` (reatribuir, anonimizar ou mensagem clara) e traduzir o erro cru do Auth
  - Origem no legado: `database/014:76`, `server.ts:89`
  - Critério de pronto: excluir usuário com lançamentos no Omie não deixa estado parcial e explica o motivo
  - Confiança: 🔴

- [ ] T-39 **(melhoria)**, Auditar as ações administrativas em `audit_logs` (papel concedido ou retirado, alçada, aprovador, inativação, exclusão, mudança de limites, com autor e valores anterior e novo)
  - Origem no legado: RN-42, lacuna 2
  - Critério de pronto: cada ação deixa linha com `actor_id`; mudar limite registra os dois valores
  - Confiança: 🔴

- [ ] T-40 **(melhoria)**, Regra de elegibilidade do aprovador designado (ter o papel `aprovador`, estar ativo, não ser o próprio colaborador) e decisão sobre redirecionar requisições em `GESTOR` ao trocar o aprovador; ajustar a mensagem de sucesso
  - Origem no legado: RN-14, RN-15, lacunas 4 e 5
  - Critério de pronto: candidatos filtrados; a mensagem diz o que de fato acontece
  - Confiança: 🔴

- [ ] T-41 **(melhoria)**, Tabela de departamentos (chave estável) no lugar do texto livre, com renomeação que atualiza `department_managers`
  - Origem no legado: RN-20, RN-21, lacuna 6
  - Critério de pronto: variação de digitação não quebra o vínculo do gestor
  - Confiança: 🔴

- [ ] T-42 **(melhoria)**, Alerta de nível sem aprovador de alçada compatível e política para aprovações pendentes quando os limites mudam
  - Origem no legado: RN-37, RN-39, lacunas 7 e 14
  - Critério de pronto: salvar limites avisa quando algum nível ficaria sem aprovador
  - Confiança: 🔴

- [ ] T-43 **(melhoria)**, Remover o código morto (`listAdminUsersClient`, `saveAdminUserRolesClient`, `setUserDepartment`, três funções `*DepartmentManager*` de `api.ts`), unificar `api.ts` e `client.ts`, unificar `DepartmentManagerEntry` e `DeptManagerEntry`; trocar `window.confirm` por diálogo próprio; paginar a lista
  - Origem no legado: `api.ts`, `client.ts`, `admin.tsx:313-321`, lacunas 15, 17 e 18
  - Critério de pronto: um só arquivo de dados por assunto; nenhuma função sem chamador
  - Confiança: 🟡

## Ordem sugerida

1. Banco: T-01 a T-06.
2. Funções puras: T-07 e T-08.
3. Cliente de dados e server functions: T-09 a T-17 (as server functions dependem de T-15).
4. Tela: T-18 a T-29 (T-18 e T-19 primeiro; T-24 a T-26 dependem de T-09 a T-13).
5. Testes: T-30 a T-33.
6. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-34 a T-43.

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1, 13: proteções só em código morto e papéis que não chegam ao usuário | T-24, T-34 |
| 2: sem auditoria administrativa | T-39 |
| 3: criação de usuário fora do painel | (sem tarefa; decidir se o painel passa a convidar) |
| 4, 5: aprovador designado sem elegibilidade e sem efeito retroativo | T-25, T-40 |
| 6: departamento em texto livre | T-22, T-26, T-41 |
| 7, 14: limites que mudam e nível sem aprovador | T-29, T-42 |
| 8, 9: leitura de limites com falha e valor inválido | T-11, T-36 |
| 10: exclusão que pode falhar | T-17, T-38 |
| 11, 12: ban sem revogar sessões e inativação não atômica | T-16, T-37 |
| 15, 16, 17, 18: código duplicado, rótulos fixos, sem paginação, `window.confirm` | T-08, T-35, T-43 |

## Lacunas Pendentes (🔴)

- Quem cria as contas e define o papel inicial além de `solicitante` (`003_assign_roles_template.sql` não foi lido por inteiro).
- Estado real das políticas em produção (ADR-016) e `GRANT` de `department_managers`.
- Quais telas usam os rótulos fixos de alçada.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P9)** — Gravar auditoria administrativa (quem, o quê, antes e depois) para papel, alçada, aprovador, departamento, gestor, limites, inativação e exclusão.
  - Origem: decisão do usuário em `questions.md` (P9); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-02 **(correção, P10)** — Ajustar o texto de sucesso da designação de aprovador para dizer que vale para requisições criadas a partir de agora.
  - Origem: decisão do usuário em `questions.md` (P10); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
