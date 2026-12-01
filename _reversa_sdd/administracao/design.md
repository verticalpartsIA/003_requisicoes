# administracao, Design Técnico

> Spec `design.md` da unit **Administração**: o COMO.
> Fontes lidas: `src/routes/admin.tsx` (`:1-1241`, por inteiro), `src/features/admin/api.ts` (`:1-179`), `client.ts` (`:1-167`) e `server.ts` (`:1-92`), por inteiro; `src/lib/approval.ts`, `src/lib/auth-token-client.ts`; `database/010`, `016`, `026`, `004_user_roles_tier_settings.sql`; chaves estrangeiras de `001`, `010`, `014`, `015`, `024` e `036` (por busca); `whatsapp/server.ts:228-237`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/admin` | `src/routes/admin.tsx` | Papel `admin`, verificado **dentro** do componente (sem `AccessGuard`) | Título "Admin — VPRequisições"; sem `validateSearch`; duas abas (`Tabs defaultValue="users"`) 🟢 (`:83-91`, `:133-190`) |

### Tipos principais 🟢

| Tipo | Campos |
|------|--------|
| `UserWithRoles` (`api.ts:4-13`) | `id`, `full_name`, `email`, `department`, `approver_id`, `active`, `whatsapp_number`, `roles: { role, approval_tier }[]` |
| `TierThresholds` (`api.ts:15-18`, repetido em `lib/approval.ts:5-8`) | `tier1_max`, `tier2_max` |
| `DepartmentManagerEntry` (`api.ts:151-155`) e `DeptManagerEntry` (`client.ts:139-143`) | `id`, `department`, `manager_user_id` (dois tipos idênticos) |
| `AdminUserItem`, `AdminUserRoleState` (`client.ts:4-16`) | Só do código morto: `roles` com `enabled` e `approvalTier` |

### Funções de dados (navegador, `supabaseBrowser`, sob RLS) 🟢

| Símbolo | Arquivo | Efeito | Chamador |
|---------|---------|--------|----------|
| `listUsersWithRoles()` | `api.ts` | `SELECT` de `profiles` (`id, full_name, email, department, approver_id, active, whatsapp_number`, por `full_name`) e de `user_roles` (`user_id, role, approval_tier`), unidos em memória | `UsersTab.load` |
| `addUserRole(userId, role, tier?)` | `api.ts` | `INSERT` em `user_roles`; envia `approval_tier` só se `!= null` | `handleAddRole` (sem tier) |
| `removeUserRole(userId, role)` | `api.ts` | `DELETE` por `user_id` e `role` | `handleRemoveRole` |
| `updateApprovalTier(userId, tier)` | `api.ts` | `UPDATE user_roles SET approval_tier` onde `role = aprovador` | `handleSetTier` |
| `getTierThresholds()` | `api.ts` | `SELECT key, value` de `settings` para `tier1_max` e `tier2_max`; `Number(value)`; padrões 1500 e 3500 | `TiersTab`, `approval.tsx`, `quotations/client.ts` (4 pontos) |
| `saveTierThresholds(t)` | `api.ts` | `UPSERT` das duas chaves por `onConflict: "key"`, com `updated_at` | `TiersTab.handleSave` |
| `setUserWhatsapp(userId, texto)` | `api.ts` | Remove não dígitos; `UPDATE profiles.whatsapp_number` (vazio vira `null`) | `handleSaveWhatsapp` |
| `setUserApprover(userId, approverId)` | `api.ts` | `UPDATE profiles.approver_id` | `handleSetApprover` |
| `setUserDepartmentClient(userId, dept)` | `client.ts` | `UPDATE profiles.department` com `trim()`, vazio vira `null` | `handleSaveDept` |
| `listDeptManagersClient()` | `client.ts` | `SELECT id, department, manager_user_id` de `department_managers` por `department` | `UsersTab.load` |
| `addDeptManagerClient(dept, userId)` | `client.ts` | `INSERT` com `department.trim()` | `handleAddGestor` |
| `removeDeptManagerClient(id)` | `client.ts` | `DELETE` por `id` | `handleRemoveGestor` |
| `setUserDepartment`, `listDepartmentManagers`, `addDepartmentManager`, `removeDepartmentManager` | `api.ts` | Cópias das quatro anteriores | **Nenhum** |
| `listAdminUsersClient`, `saveAdminUserRolesClient` | `client.ts` | Modelo antigo (lista de cinco papéis e gravação em lote com validações) | **Nenhum** |

### Server functions 🟢 (`server.ts`, `createServerFn`, método `POST`, chave de serviço)

| Função | Entrada (zod) | Efeito |
|--------|---------------|--------|
| `setUserActive` | `accessToken` (texto não vazio), `targetUserId` (UUID), `active` (booleano) | Valida token e `admin`; recusa inativar a si mesmo; `PUT /auth/v1/admin/users/<id>` com `ban_duration` (`"87600h"` ou `"none"`); `PATCH profiles.active` (`Prefer: return=minimal`); devolve `{ ok: true }` |
| `deleteUserAccount` | `accessToken`, `targetUserId` | Valida token e `admin`; recusa excluir a si mesmo; `PATCH profiles` (limpa `approver_id` que aponta ao alvo); `DELETE department_managers` do alvo; `DELETE /auth/v1/admin/users/<id>`; `{ ok: true }` |

Funções internas: `assertIsAdmin(userId)` (lê `user_roles` com `role=eq.admin` e `limit=1`; lança "Apenas administradores podem executar esta ação.") e `authAdminRequest(path, método, corpo?)` (chama a API de administração do Auth com a chave de serviço; erro lança o texto da resposta ou "Auth admin respondeu com status N."). 🟢

`getAccessToken()` (`lib/auth-token-client.ts`) lê a sessão do navegador; sem token lança "Sessão expirada. Faça login novamente." 🟢

### Funções puras (`lib/approval.ts`) 🟢

| Símbolo | Efeito |
|---------|--------|
| `DEFAULT_TIER_THRESHOLDS` | `{ tier1_max: 1500, tier2_max: 3500 }` |
| `getApprovalLevelForValue(valor, limites = padrão)` | `<= tier1_max` → 1; `<= tier2_max` → 2; senão 3 |
| `approvalLevelLabels(limites)` | Rótulos "Nível N — …" com os limites configurados; a 2ª faixa começa em `tier1_max + 0,01` |
| `APPROVAL_LEVEL_LABELS`, `APPROVAL_LEVEL_SHORT_LABELS` | Rótulos **fixos** com 1.500 e 3.500 |

### Modelo de dados 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `profiles` | `id`, `full_name`, `email`, `department`, `approver_id` (`016`, referência a `profiles`, `ON DELETE SET NULL`), `active` (`016`, `boolean not null default true`), `whatsapp_number` (`026`, texto só com dígitos) |
| `user_roles` | `user_id`, `role`, `approval_tier` (1 a 3) |
| `settings` | `key` (chave primária), `value` (texto), `updated_at`; chaves `tier1_max`, `tier2_max` |
| `department_managers` | `id`, `department` (texto), `manager_user_id` (referência a `profiles`, `ON DELETE CASCADE`), `created_at`, `UNIQUE (department, manager_user_id)` |
| `requisitions.approver_id` | Carimbado na criação pelo gatilho `trg_stamp_requisition_approver` (`016`) |

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `user_roles` | `SELECT` o próprio ou `admin`; `INSERT`/`UPDATE`/`DELETE` só `admin` (`002:186-200`) |
| `profiles` | `SELECT`/`UPDATE` o próprio ou `admin` (`002:164-184`) |
| `settings` | `SELECT` qualquer autenticado; escrita só `admin` (`settings_manage_admin`) (`004_user_roles_tier_settings`) |
| `department_managers` | `admin_all_dept_managers` (`FOR ALL`, `admin` por consulta direta a `user_roles`); `manager_read_own` (`SELECT` das próprias linhas) (`010`) |

## Fluxo Principal

### A. Abrir o painel

1. `AdminPage` lê `hasRole("admin")` e `isLoading` do contexto. Sem papel e já carregado: `toast.error("Acesso restrito ao administrador.")` e `navigate({ to: "/" })`; devolve `null`. Durante o carregamento: indicador. (`admin.tsx:133-152`)
2. Com papel: título, abas "Usuários e Papéis" e "Alçadas de Aprovação". (`:154-188`)
3. `UsersTab` chama `load()`: `listUsersWithRoles` e `listDeptManagersClient` em paralelo; preenche `users`, `deptManagers` e o mapa `editingDept` (departamento atual por usuário). Erro: `toast.error`. (`:208-231`)

### B. Alterar papéis, alçada e vínculos (painel de detalhe)

1. "Ver detalhes" abre um `Sheet` lateral com `UserDetailContent` (um usuário por vez, `detailUserId`). (`:605-629`)
2. Cada ação chama a função de dados, depois **atualiza o estado local** com `patchUser` e mostra `toast.success`; em erro, `toast.error` e o estado local **não** muda. (`:239-311`)
3. A lista de papéis disponíveis para adicionar é `ALL_ROLES` menos os que o usuário já tem. (`:864-865`)
4. As sugestões de departamento e a lista do menu "Gestor de" vêm de `knownDepartments` (departamentos distintos entre todos os usuários). (`:880-882`)
5. O botão "Salvar" de departamento e de WhatsApp só aparece quando o texto difere do salvo. (`:868-873`, `:1025`, `:1049`)

### C. Inativar e reativar

1. Em `UserRow`, o menu "Ações" oferece "Ver detalhes", "Inativar" ou "Reativar" e "Excluir"; os dois últimos ficam desabilitados para o próprio usuário. (`:783-821`)
2. `handleToggleActive`: para inativar, `window.confirm`; chama `setUserActive` com `getAccessToken()`; em sucesso, `patchUser(active)` e `toast.success`. (`:313-333`)
3. Servidor: `verifyAccessToken` → `assertIsAdmin` → recusa o próprio → `PUT` do `ban_duration` → `PATCH profiles.active`. (`server.ts:42-61`)

### D. Excluir

1. "Excluir" abre `deleteTarget`; o diálogo mostra o nome e avisa que é irreversível. (`:632-675`)
2. `confirmDelete` chama `deleteUserAccount`; em sucesso, remove o usuário e seus gestores do estado local e fecha o diálogo; `deleting` impede cancelar durante a chamada. (`:339-355`)
3. Servidor: `verifyAccessToken` → `assertIsAdmin` → recusa o próprio → `PATCH profiles` (limpa `approver_id`) → `DELETE department_managers` → `DELETE` no Auth. (`server.ts:71-92`)

```mermaid
sequenceDiagram
  participant A as Admin (navegador)
  participant S as Server function
  participant G as Auth (GoTrue admin)
  participant D as Postgres (service role)
  A->>S: { accessToken, targetUserId, ... }
  S->>G: GET /auth/v1/user (verifica o token)
  S->>D: user_roles (assertIsAdmin)
  alt inativar ou reativar
    S->>G: PUT admin/users/id (ban_duration)
    S->>D: PATCH profiles.active
  else excluir
    S->>D: PATCH profiles approver_id = null
    S->>D: DELETE department_managers
    S->>G: DELETE admin/users/id (cascata em profiles e user_roles)
  end
  S-->>A: { ok: true } ou erro
```

### E. Limites das alçadas

1. `TiersTab` guarda `thresholds` (inicial 1500 e 3500) e chama `getTierThresholds()` ao montar; erro mostra `toast.error`, e `loading` desliga no `finally`. (`:1120-1133`)
2. As faixas são recalculadas na tela a cada digitação (cartões azul, verde e laranja). (`:1171-1188`)
3. `handleSave`: valida `tier1_max > 0` e `tier2_max > tier1_max`; `saveTierThresholds`; `toast`. (`:1135-1150`)
4. Os campos numéricos têm `min=1` e `step=0,01`; o valor vira `Number(e.target.value)`, de modo que campo vazio vira 0. (`:1192-1220`)

### F. Carimbo do aprovador (no banco)

1. Ao inserir uma requisição, o gatilho `stamp_requisition_approver` (`SECURITY DEFINER`) preenche `approver_id` se estiver nulo, a partir do perfil do solicitante (por `requester_profile_id` ou por e-mail em minúsculas, preferindo o `id`). (`016:21-45`)
2. Só se aplica à inserção; a migração fez, uma vez, o preenchimento das requisições então em `GESTOR`. (`016:47-54`)

## Fluxos Alternativos

- **Falha ao carregar a lista:** `toast.error`; as listas ficam como estavam (vazias na primeira vez). 🟢
- **Falha ao gravar:** `toast.error` com a mensagem do banco (por exemplo, política de RLS, duplicidade); o estado local não é alterado. 🟢
- **Designar o mesmo gestor duas vezes:** a restrição `UNIQUE (department, manager_user_id)` recusa; a lista de departamentos já exclui os que o usuário gerencia. 🟢
- **Designar sem escolher departamento:** `toast.error("Informe o nome do departamento.")`. 🟢
- **Designar gestor atualiza por recarga:** `handleAddGestor` chama `load(false)` (sem indicador) para ver o novo vínculo; remover atualiza o estado local. 🟢 (`:357-381`)
- **Salvar departamento:** além de gravar, atualiza `department` no estado local; **não** relê `department_managers`. 🟢
- **Inativar a si mesmo ou excluir a si mesmo:** a tela desabilita as duas ações; o servidor recusa as duas. 🟢
- **Token ausente ou inválido:** `getAccessToken` lança "Sessão expirada…"; o servidor lança "Sessão inválida ou expirada…". 🟢
- **Chamador sem papel `admin`:** o servidor lança "Apenas administradores podem executar esta ação." 🟢
- **Auth recusa a operação:** o texto da resposta vira a mensagem de erro. 🟢
- **Filtros sem resultado:** "Nenhum usuário encontrado com os filtros atuais." (tabela) e o mesmo texto no cartão (visão por departamento). 🟢
- **Usuário excluído enquanto aparece em outro lugar:** gestor de departamento excluído aparece como "Usuário removido" no cartão; usuário sem nome aparece como "Sem nome". 🟢
- **Aprovador sem alçada:** alerta âmbar "—" na tabela; o menu de alçada mostra "Não definida". 🟢

## Dependências

- **Supabase** (`supabaseBrowser` e, no servidor, `supabaseRest` com chave de serviço): `profiles`, `user_roles`, `settings`, `department_managers`. 🟢
- **Auth/GoTrue administrativo:** `PUT` e `DELETE` em `/auth/v1/admin/users/<id>` com a chave de serviço (`getSupabaseEnv`). 🟢
- **`lib/server-auth::verifyAccessToken`** e **`lib/auth-token-client::getAccessToken`**. 🟢
- **`features/auth/auth-context`** (`useAuth`: `hasRole`, `isLoading`, `user`; tipo `AppRole`). 🟢
- **UI:** `Card`, `Button`, `Input`, `Label`, `Tabs`, `Select`, `DropdownMenu`, `Sheet`, `Dialog`, `Separator`; `lucide-react`; `sonner`. 🟢
- **`@tanstack/react-router`** (`createFileRoute`, `useNavigate`). 🟢
- **Consumidores da unit:** `quotations/client.ts` (limites no cálculo do nível, quatro pontos), `approval.tsx` (`getTierThresholds`, rótulos), `whatsapp/server.ts` (cópia da leitura de limites e uso de `whatsapp_number`, `approver_id` e papéis), `gestor/api.ts` (`department_managers`, `approver_id`), `approvals/quick-link.server.ts`, `vpclick/server.ts`, `logs/api.ts`, `purchases/api.ts` (referências a `approver_id` e limites por busca). 🟡 (só contagem por busca)
- **Unidades vizinhas:** `autenticacao-e-papeis` (papéis, `verifyAccessToken`), `gestor-departamento`, `aprovacao`, `cotacao`, `whatsapp-sla-links-rapidos`. 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Gravação direta do navegador sob RLS para papéis, limites e perfis (ADR-002) | `api.ts`, `client.ts`, `002:164-200` | 🟢 |
| Server function só onde é preciso a API de administração do Auth (inativar e excluir), com token e papel verificados | `server.ts` | 🟢 |
| Inativar por `ban_duration` de 87600 h (~10 anos) mais um espelho em `profiles.active` | `server.ts:49-58` | 🟢 |
| Excluir conta no Auth e deixar a cascata remover perfil e papéis; históricos ficam por `SET NULL` | `server.ts:89`, `001` | 🟢 |
| Edição por usuário num painel lateral, lista só de leitura | comentário em `admin.tsx:391-393` | 🟢 |
| Atualização local do estado após gravar, sem recarregar, para não "pular" a página | `admin.tsx:233-237` | 🟢 |
| Confirmação forte (diálogo) só na exclusão; `window.confirm` na inativação | `admin.tsx:313-321`, `:335-338` | 🟢 |
| Aprovador designado por pessoa e carimbado na requisição no momento da criação (ADR-003) | `016` | 🟢 |
| Gestor de departamento ligado por **texto** igual, com sugestões por `datalist` | `010`, `admin.tsx:874-882` | 🟢 |
| Alçada por faixa de valor com dois limites configuráveis em `settings`, padrões no código e na migração | `lib/approval.ts`, `004_user_roles_tier_settings` | 🟢 (ADR-004) |
| Leitura de limites copiada no servidor de WhatsApp, com o mesmo padrão | `whatsapp/server.ts:228-237` | 🟢 |
| Número de WhatsApp guardado só com dígitos | `api.ts:130-137`, `026` | 🟢 |

## Estado Interno

- **`AdminPage`:** nenhum estado próprio; usa o contexto. 🟢
- **`UsersTab`:** `users`, `deptManagers`, `loading`, `editingDept`, `editingWhatsapp`, `newGestorDept`, `search`, `roleFilter`, `statusFilter`, `viewMode`, `detailUserId`, `deleteTarget`, `deleting`. 🟢 (`:192-206`)
- **Derivados:** `filteredUsers`, `detailUser`, `departmentGroups`, e dentro do detalhe `existingRoles`, `availableRoles`, `aprovadorEntry`, `userManagers`, `currentDept`, `deptChanged`, `currentWhatsapp`, `whatsappChanged`, `knownDepartments`, `approver`. 🟢
- **`TiersTab`:** `thresholds`, `loading`, `saving`. 🟢 (`:1121-1126`)
- **Persistência:** nenhuma no navegador; tudo no banco. Rascunhos de departamento e WhatsApp se perdem ao recarregar. 🟢
- **Estado no banco:** `profiles`, `user_roles`, `settings`, `department_managers`, `auth.users` (bloqueio). 🟢
- **Desvio entre estado local e banco:** o mapa `editingDept` só é recarregado em `load()`; depois de salvar, o valor salvo permanece no mapa, e `deptChanged` compara com `user.department` atualizado. 🟡

## Observabilidade

- **Nenhum registro** das ações administrativas em `audit_logs`; o rastro possível é o do Auth (bloqueio, exclusão) e `settings.updated_at` (data da última mudança de limites, sem autor). 🟢
- `profiles.updated_at` (gatilho) mostra quando o perfil mudou, sem dizer quem nem o quê. 🟡 (gatilho citado em `001`, não relido)
- Erros ao usuário: `toast` com a mensagem crua do banco ou do Auth. 🟢
- Sem `console.*` na unit. 🟢

## Riscos e Lacunas

- 🔴 **Proteções só em código morto:** `saveAdminUserRolesClient` (pelo menos um papel, não remover o próprio `admin`, aprovador com alçada) não é chamada; a tela viva grava papel a papel sem essas regras. O admin pode se rebaixar, e a página continua aberta até recarregar. 🟢
- 🔴 **Sem auditoria administrativa:** nenhuma concessão de papel, mudança de limite, inativação ou exclusão deixa rastro de quem fez. 🟢
- 🔴 **Exclusão pode falhar e não é reversível:** `omie_purchase_orders.created_by` referencia `profiles(id)` sem `ON DELETE`; o erro vem do Auth, cru. Depois de excluído, nada é recuperável. 🟡
- 🔴 **Leitura de limites com falha mostra padrões como reais:** `TiersTab` começa com 1500 e 3500; se `getTierThresholds` falhar, salvar grava esses valores. 🟡 (`admin.tsx:1121-1150`)
- 🟡 **`settings.value` sem validação no banco:** `Number()` pode dar `NaN`, e `?? padrão` não o substitui; a validação (`> 0`, `tier2 > tier1`) existe só na tela. 🟢
- 🟡 **Inativar não atômico:** `PUT` do bloqueio e `PATCH` do perfil em sequência; falha na segunda deixa `active = true` com o login bloqueado. 🟢
- 🟡 **Bloqueio não derruba sessão aberta:** tokens já emitidos valem até expirar; o login do app não consulta `profiles.active`. 🟡
- 🟡 **Mudança de limites sem efeito retroativo:** `approvals.approval_level` já gravado não muda. 🟡
- 🟡 **Aprovador designado sem regra de elegibilidade e sem efeito retroativo** (RN-14, RN-15). 🟢 / 🟡
- 🟡 **Departamento em texto livre como chave** e renomear sem atualizar `department_managers`. 🟢
- 🟡 **Código duplicado e morto** (`api.ts` e `client.ts` com funções gêmeas; seis funções sem chamador). 🟢
- 🟡 **Dois tipos idênticos para o gestor** (`DepartmentManagerEntry` e `DeptManagerEntry`) e dois `TierThresholds` (`api.ts` e `lib/approval.ts`). 🟢
- 🟡 **Rótulos fixos de alçada** com os valores 1.500 e 3.500 escritos no código; só `approvalLevelLabels(limites)` acompanha a configuração. 🟢
- 🟡 **`window.confirm`** para inativar e nenhum aviso ao reativar. 🟢
- 🟡 **Lista inteira em memória**, sem paginação, e duas consultas sem erro individual (um erro nas duas mostra a mensagem da primeira falha). 🟡
- 🟡 **`department_managers` sem `GRANT` visível** na migração; depende dos privilégios padrão do projeto. 🟡
- 🔴 **Testes:** nenhum para a tela, as funções de dados, `server.ts` nem `approval.ts`. 🟢
- 🔴 **Cobertura:** não li `003_assign_roles_template.sql` por inteiro, a edição de perfil pelo próprio usuário, os usos de `APPROVAL_LEVEL_*` fora do arquivo e o estado de produção das políticas (ADR-016); o gatilho `updated_at` de `profiles` não foi relido nesta passada.
