# autenticacao-e-papeis, Design Técnico

> Spec `design.md` da unit **Autenticação e Papéis**: o COMO.
> Fontes lidas: `src/features/auth/auth-context.tsx` (`:1-254`) e `__tests__/auth-context.test.tsx` (`:1-127`), `src/components/access-guard.tsx`, `src/lib/supabase-browser.ts`, `src/lib/server-auth.ts`, `src/lib/env.ts`, `src/lib/supabase-error.ts`, `src/lib/track-activity.ts`, `src/routes/__root.tsx` (`:1-196`), `login.tsx`, `forgot-password.tsx`, `reset-password.tsx`, `src/components/app-sidebar.tsx`, `database/001` (`:1-70`), `002` (`:1-352`), `004` (as duas), `005`, `033`, e `admin/server.ts` (`:1-60`).
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rotas

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/login` | `routes/login.tsx` | Pública | `validateSearch` aceita `redirect` (texto, padrão `/`); com sessão, o `__root` leva a `/` 🟢 |
| `/reset-password` | `routes/reset-password.tsx` | Pública | Formulário só com `session` e `isRecoverySession` 🟢 |
| `/forgot-password` | `routes/forgot-password.tsx` | **Não pública** (cai no redirecionamento de login) | Mesmo recurso do diálogo do `/login` 🟢 |
| `/aprovar/<token>`, `/pedido-comando/<token>` | outras units | Públicas | Listadas em `isPublicRoute` pelo prefixo 🟢 |
| qualquer outra | — | Exige sessão | Sem sessão: `/login?redirect=<href>` 🟢 |

### Contexto `useAuth()` 🟢 (`auth-context.tsx:34-49`)

| Campo / função | Tipo | Observação |
|----------------|------|------------|
| `isLoading` | `boolean` | Verdadeiro na abertura e no login de **outro** usuário |
| `session`, `user` | `Session \| null`, `User \| null` | Do Supabase |
| `profile` | `{ id, full_name, department, email } \| null` | De `profiles` |
| `roles` | `AppRole[]` | Derivado de `roleAssignments` |
| `roleAssignments` | `{ role, approvalTier }[]` | De `user_roles` |
| `approvalTier` | `1 \| 2 \| 3 \| null` | Maior alçada entre as linhas `aprovador` |
| `isRecoverySession` | `boolean` | Ver RN-07 |
| `signInWithPassword(email, senha)` | `Promise<void>` | Lança o erro do Supabase |
| `signOut()` | `Promise<void>` | Lança o erro do Supabase |
| `refreshProfile()` | `Promise<void>` | Relê perfil e papéis do usuário atual; **sem chamador encontrado** em `src` (busca por `refreshProfile`) 🟡 |
| `hasRole(role)` | `boolean` | `roles.includes(role)` |
| `resetPasswordForEmail(email, redirectTo)` | `Promise<void>` | Lança o erro |
| `updatePassword(novaSenha)` | `Promise<void>` | `auth.updateUser({ password })` |

`useAuth` lança "useAuth must be used within AuthProvider." fora do provedor. 🟢

`AppRole`: `admin`, `solicitante`, `cotador`, `comprador`, `aprovador`, `almoxarife`, `expedicao`. 🟢

### Componentes e funções

| Símbolo | Assinatura | Observação |
|---------|-----------|------------|
| `AuthProvider` | `({ children })` | Montado em `RootComponent`, envolve `ProtectedApp` |
| `AccessGuard` | `({ roles: AppRole[], children })` | Passa com ao menos um papel; senão mostra "Acesso restrito" |
| `ProtectedApp` | — (em `__root.tsx`) | Tela de abertura, redirecionamentos, casca com menu |
| `AppSidebar` | — | Menu por papel, rodapé com nome, papéis e "Sair" |
| `friendlySupabaseError(error)` | `unknown => string` | Tradução de erros; usada pelo login |
| `verifyAccessToken(token)` | `string => Promise<string>` | Valida no GoTrue e devolve o `id` do usuário (`server-auth.ts`) |
| `getSupabasePublicEnv()` / `getSupabaseEnv()` | — | URL e chave pública; mais a chave de serviço |
| `trackEnter(email, nome)` / `trackExit(email, nome)` | `void` | Rastro de acesso ao portal |

### Funções SQL e gatilhos 🟢

| Símbolo | Tipo | Efeito |
|---------|------|--------|
| `private.has_role(role)` | `SECURITY DEFINER`, `STABLE`, `search_path = public, private` | Existe linha em `user_roles` do `auth.uid()` com o papel |
| `private.has_any_role(roles[])` | idem | Idem, com qualquer dos papéis |
| `private.can_view_requisition(id)` | idem | Criador, requisitante, ou `admin`/`comprador`/`cotador`/`aprovador`/`almoxarife` (versão da `033`) |
| `private.can_approve_level(nível)` | idem | `admin` ou `aprovador` com `approval_tier ≥ nível` (`004`) |
| `public.handle_new_user()` | `SECURITY DEFINER`, gatilho `on_auth_user_created` em `auth.users` | Cria/atualiza o perfil e dá o papel `solicitante` |
| `public.set_audit_actor()` | `SECURITY DEFINER`, gatilho `audit_logs_set_actor` | Preenche `actor_id` e `actor_name` |
| `public.set_updated_at()` | gatilho | `updated_at` das tabelas |

### Modelo de dados 🟢

| Tabela / tipo | Campos relevantes |
|---------------|-------------------|
| `app_role` (enum) | `admin`, `solicitante`, `comprador`, `aprovador`, `almoxarife` (`001`) + `cotador` (`032`) + `expedicao` (`034`) |
| `profiles` | `id` (= `auth.users.id`, `ON DELETE CASCADE`), `full_name`, `department`, `email`, `created_at`, `updated_at`; a unit `administracao` usa também `active` (`admin/server.ts:54-58`) |
| `user_roles` | `id`, `user_id` (`ON DELETE CASCADE`), `role`, `created_at`, `approval_tier` (`004`, 1 a 3) |
| `settings` | `key`, `value`, `updated_at` (alçadas `tier1_max`, `tier2_max`; unit `administracao`) |

### Políticas de acesso (RLS) 🟢

| Alvo | Quem pode |
|------|-----------|
| `profiles` `SELECT`/`UPDATE` | O próprio ou `admin` (`profiles_select_self_or_admin`, `profiles_update_self_or_admin`, `002:164-184`); sem política de `INSERT` (o gatilho é `SECURITY DEFINER`) |
| `user_roles` `SELECT` | O próprio ou `admin` (`002:186-193`) |
| `user_roles` `INSERT`/`UPDATE`/`DELETE` | Só `admin` (`user_roles_manage_admin`, `for all`, `002:195-200`) |
| `settings` | `SELECT` para autenticado; escrita só `admin` (`004_user_roles_tier_settings`) |
| `requisitions` `SELECT` | `can_view_requisition` (`002:202-206`) |
| `requisitions` `INSERT` | Qualquer autenticado (`005`, substitui a política restrita da `002`) |
| `audit_logs` `INSERT` | Qualquer autenticado (`005`); `SELECT` por `audit_logs_select_authorized` (`002`; a `005` só cria uma política de leitura aberta **se não houver nenhuma**) |

`GRANT`: `profiles` select e update; `user_roles` select, insert, update e delete; `anon` perde tudo nas tabelas principais. 🟢 (`002:8-27`)

## Fluxo Principal

### A. Abertura do app

1. `RootComponent` inicia a verificação de versão (`startVersionCheck`) e monta `AuthProvider` > `ProtectedApp`. (`__root.tsx:91-99`)
2. `AuthProvider` chama `getSession` e `getUser` em paralelo, disputando com um limite de 8 s (`Promise.race`). (`auth-context.tsx:110-119`)
3. Com usuário, lê `profiles` (`maybeSingle`) e `user_roles` em paralelo e preenche perfil, papéis e atribuições. Sem usuário, nada. Em exceção (limite, rede, leitura), segue sem preencher. `isLoading` desliga no `finally`. (`:126-138`)
4. Em paralelo, lê a URL para `isRecoverySession` e assina `onAuthStateChange`. (`:143-191`)
5. `ProtectedApp` mostra a tela de abertura enquanto `isLoading` **ou** o vídeo não tiver acabado (fim, erro ou 12 s). (`__root.tsx:113-117`, `:134`)
6. Depois: rota pública passa direto; sem sessão leva a `/login?redirect=<href>`; com sessão em `/login` leva a `/`; senão, casca com menu e `Outlet`. (`:162-195`)

```mermaid
flowchart TD
  A[Abrir app] --> B[getSession + getUser, limite 8 s]
  B -->|sem usuário ou falha| C[sem sessão]
  B -->|usuário| D[profiles + user_roles]
  D -->|erro| E[sessão sem papéis]
  D -->|ok| F[perfil e papéis prontos]
  C --> G{isLoading ou vídeo?}
  E --> G
  F --> G
  G -->|ainda| H[tela de abertura até 12 s]
  G -->|pronto| I{rota pública?}
  I -->|sim| J[Outlet]
  I -->|não, sem sessão| K[/login?redirect=href/]
  I -->|não, com sessão| L[casca + menu + Outlet]
```

### B. Eventos de autenticação (`onAuthStateChange`)

1. Todo evento atualiza `session`, `user` e `isRecoverySession = (evento === "PASSWORD_RECOVERY")`. (`:150-152`)
2. Mesmo usuário já carregado: sai sem mexer em `isLoading` (RN-04). (`:159-161`)
3. Sem usuário: zera tudo, `isLoading = false`. (`:163-171`)
4. Usuário novo ou não carregado: marca `pendingUserIdRef`, liga `isLoading`, carrega perfil e papéis; descarta o resultado se o usuário pendente mudou; em erro, não marca `loadedUserIdRef` (nova tentativa no próximo evento); `isLoading` desliga no `finally`. (`:173-190`)

### C. Login e redirecionamento

1. `LoginPage` valida e-mail e senha preenchidos; chama `signInWithPassword(email.trim(), senha)`. (`login.tsx:43-62`)
2. Em sucesso: `toast` e `navigate({ href: redirect || "/" })`; um efeito também navega assim que `session` aparece (inclui a entrada por SSO). (`:37-41`, `:56`)
3. Em erro: `toast.error(friendlySupabaseError(error))`.
4. `__root` redireciona `/login` com sessão para `/` (`:172-174`); o efeito do login pode disputar com ele, vencendo o destino do `redirect` ou `/` conforme a ordem de renderização. 🟡

### D. Entrada pelo portal (SSO)

1. O portal gera um link mágico (edge function `sso-proxy`, fora deste repositório) e redireciona com `#access_token=…&refresh_token=…`. (`supabase-browser.ts:6-14`)
2. O cliente (`flowType: "implicit"`, `detectSessionInUrl: true`) lê o `#hash`, abre a sessão e emite `SIGNED_IN`. (`:15-22`)
3. O fluxo B carrega perfil e papéis; o usuário cai no app. 🟢
4. O papel `solicitante` do usuário recém-criado vem do gatilho `handle_new_user` se a conta for nova. 🟡 (o `sso-proxy` não foi lido)

### E. Recuperação de senha

1. Em `/login`, "Esqueci minha senha" abre um diálogo; envia `resetPasswordForEmail(email, <origem>/reset-password)` e mostra a mensagem neutra. (`login.tsx:64-86`)
2. O e-mail do Supabase leva a `/reset-password` com `type=recovery`; `isRecoverySession` fica verdadeiro pela URL e pelo evento `PASSWORD_RECOVERY`. (`auth-context.tsx:143-152`)
3. O formulário valida 8 caracteres e a confirmação, chama `updatePassword`, depois `signOut`, e leva ao login. (`reset-password.tsx:28-53`)

### F. Server function com identidade

1. O cliente envia `accessToken` no corpo do `POST` (a sessão do `supabaseBrowser`). 🟢 (`server-auth.ts:3-8`)
2. A função chama `verifyAccessToken(token)`: `GET <url>/auth/v1/user` com `apikey` (chave pública) e `Authorization: Bearer <token>`; sem `ok` ou sem `id`, lança. (`:10-28`)
3. Opcional: checa o papel por conta própria. `assertIsAdmin` lê `user_roles` com a chave de serviço (`admin/server.ts:7-14`). Em `analytics` e `logs`, **nada** além da identidade. 🟢

```mermaid
sequenceDiagram
  participant B as Navegador
  participant S as Server function
  participant G as GoTrue
  participant D as Postgres (service role)
  B->>S: POST { accessToken, ... }
  S->>G: GET /auth/v1/user (Bearer token)
  G-->>S: { id } ou erro
  S->>D: user_roles do id (só quando a função exige admin)
  S->>D: operação com service role
  S-->>B: resultado
```

## Fluxos Alternativos

- **Sessão salva, mas a abertura estoura 8 s:** o app segue sem sessão e leva ao login; `INITIAL_SESSION`/`SIGNED_IN` posteriores, se chegarem, recarregam o usuário (fluxo B). 🟡
- **Perfil e papéis não carregam:** sessão ativa, `roles = []`; menu sem módulos, rodapé "Sem papel definido", `AccessGuard` nega tudo; o próximo evento do mesmo usuário tenta de novo. 🟢
- **Voltar à aba / renovar token:** só atualiza a sessão. 🟢
- **Outro usuário entra na mesma aba:** `isLoading` volta a `true` e a tela de abertura reaparece (o vídeo não reinicia: `bootVideoEnded` já é `true`, então só o indicador de carga some e o app volta ao normal). 🟡 (`__root.tsx:134`)
- **Sair:** `signOut` lança em erro e o menu mostra `toast.error`; em sucesso, `SIGNED_OUT` zera o estado e o `__root` redireciona. 🟢
- **Link de recuperação vencido ou sem sessão:** aviso e botão para o login. 🟢
- **Link do WhatsApp com sessão expirada:** `/login?redirect=/approval?req=…`, depois de entrar, volta ao destino. 🟢
- **Papel insuficiente:** cartão "Acesso restrito" na própria rota; o menu já não mostra o item. 🟢
- **`VITE_SUPABASE_*` ausente:** o módulo `supabase-browser.ts` lança ao ser importado; o app não sobe. 🟢
- **Token inválido em server function:** erro "Sessão inválida ou expirada. Faça login novamente." 🟢
- **Rastro sem chave ou sem `sessionStorage`:** não-fazer silencioso. 🟢

## Dependências

- **`@supabase/supabase-js`** (`createClient`, `auth.*`), **`@tanstack/react-router`** (`createRootRoute`, `Navigate`, `useRouterState`, `createFileRoute`, `useNavigate`), **React** (contexto, `useRef`, `useMemo`). 🟢
- **Supabase** (Auth/GoTrue e Postgres): `profiles`, `user_roles`, `auth.users`. 🟢
- **Portal `vpsistema.com`** (outro projeto Supabase): edge function `sso-proxy` (link mágico) e `track-activity` (URL fixa em `track-activity.ts:10-11`). 🟢 / 🟡 (o conteúdo delas não foi lido)
- **`lib/version-check`** (`startVersionCheck`, `formatBuildTimeShort`) e **`lib/build-info.generated`** (`BUILD_TIME`). 🟡 (não lidos)
- **`sonner`**, **`lucide-react`**, componentes de UI (`Card`, `Input`, `Button`, `Label`, `Dialog`, `Sidebar`). 🟢
- **Variáveis de ambiente:** `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `VITE_TRACK_ACTIVITY_KEY`. 🟢
- **Arquivo estático:** `/boot-video.mp4`, `/logo-vp.png`. 🟢
- **Consumidores:** praticamente todas as rotas (`useAuth`, `AccessGuard`) e as server functions de `admin`, `gestor`, `analytics`, `logs` e `requisitions` (`verifyAccessToken`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Autorização imposta no banco por RLS; a tela só orienta | `002:164-352`, `access-guard.tsx` | 🟢 |
| Papéis em tabela própria, N por usuário, com alçada na mesma linha | `001`, `004` | 🟢 |
| Funções de papel `SECURITY DEFINER` com `search_path` fixo (evitam recursão de RLS) | `002:44-95` | 🟢 |
| Novo papel por `ALTER TYPE … ADD VALUE` em migração separada da RLS | `032`, `033`, `034` (cabeçalhos) | 🟢 |
| Perfil e papel padrão criados por gatilho em `auth.users` | `002:97-124` | 🟢 |
| `flowType: "implicit"` para aceitar o SSO do portal por `#hash` | `supabase-browser.ts:6-22` | 🟢 |
| Dois projetos Supabase distintos (portal e requisições): sessão não é compartilhada, o portal gera o link no projeto deste app | `supabase-browser.ts:6-10` | 🟢 |
| Limite de 8 s na abertura, com queda para "sem sessão" | `auth-context.tsx:112-138` | 🟢 |
| Revalidação da mesma sessão não recarrega nem liga `isLoading` | `auth-context.tsx:154-161`, teste | 🟢 |
| Refs para distinguir usuário carregado e usuário pendente (evita corrida) | `auth-context.tsx:84-89`, `:173-190` | 🟢 |
| `isRecoverySession` calculado por URL **e** por evento | `auth-context.tsx:143-152` | 🟢 |
| Destino do login guardado como `href` completo (caminho + busca) | `__root.tsx:106-111` | 🟢 |
| Lista de rotas públicas escrita à mão no `__root` | `__root.tsx:162-166` | 🟢 |
| Tela de abertura com vídeo, com saída por tempo para nunca travar | `__root.tsx:113-117` | 🟢 |
| Identidade nas server functions por ida ao GoTrue, nunca pelo corpo | `server-auth.ts:3-8` | 🟢 |
| Token no corpo do `POST`, não no cabeçalho `Authorization` | `admin/server.ts:34-43` | 🟢 |
| Rastro de acesso fire-and-forget, `sendBeacon` na saída, sem rede = sem efeito | `track-activity.ts` | 🟢 |
| Mensagem neutra na recuperação de senha (não revela se a conta existe) | `login.tsx:78` | 🟢 |
| Visibilidade do menu em uma única lista de `if` por URL, separada das guardas das rotas | `app-sidebar.tsx:90-109` | 🟢 |

## Estado Interno

- **`AuthProvider`:** `isLoading` (padrão `true`), `session`, `user`, `profile`, `roles`, `roleAssignments`, `isRecoverySession`; refs `loadedUserIdRef` e `pendingUserIdRef`. 🟢 (`:77-89`)
- **Derivados:** `approvalTier` (`useMemo`), objeto do contexto (`useMemo` com nove dependências). 🟢 (`:199-241`)
- **`ProtectedApp`:** `bootVideoEnded`, e valores do roteador (`currentPath`, `currentHref`). 🟢 (`__root.tsx:101-117`)
- **`LoginPage`:** `email`, `password`, `isSubmitting`, `isForgotPasswordOpen`, `resetEmail`, `isResetSubmitting`. 🟢
- **`ResetPasswordPage`:** `password`, `confirmPassword`, `isSubmitting`. 🟢
- **Persistência:** a sessão do Supabase (armazenamento do navegador, `persistSession`), `sessionStorage` com o id de rastro (`vp_track_activity_session_id`). Nada mais. 🟢
- **Estado no banco:** `auth.users`, `profiles`, `user_roles`. 🟢

## Observabilidade

- Sem logs em nenhum ponto de auth: falhas de leitura de perfil, limite de 8 s e erros do rastro são **silenciados** (`catch` vazio). 🟢
- Erros ao usuário: `toast` (login, recuperação, saída) e o cartão "Acesso restrito". 🟢
- Rastro de acesso: eventos `enter` e `exit` no portal (visíveis só lá). 🟢
- Ator das ações: `audit_logs.actor_id` e `actor_name` pelo gatilho; colunas `created_by`, `buyer_id` e `received_by` por padrão `auth.uid()`. 🟢
- Não há registro de tentativas de login, de recusas por papel nem de uso de `verifyAccessToken` nesta aplicação (o GoTrue guarda os seus). 🟡

## Riscos e Lacunas

- 🔴 **Tela de abertura sobre rotas públicas:** o vídeo (até 12 s) atrasa a página do link de aprovação de 24 h e o formulário M7. 🟢 (`__root.tsx:134`)
- 🔴 **`redirect` sem validação:** o texto da URL vai a `navigate({ href })` sem checar se é interno. 🟢 (`login.tsx:19-24`, `:39`)
- 🔴 **Várias server functions sem identidade ou papel** (`analytics`, `logs`, `requisitions`, e as listadas em `permissions.md`): só `verifyAccessToken`, ou nada. A guarda de tela não as protege. 🟢
- 🔴 **Autoedição de `profiles`:** `profiles_update_self_or_admin` permite ao usuário gravar qualquer coluna do próprio perfil, inclusive `department` (usado no escopo do gestor) e `email`. 🟢 (`002:173-184`; a tela de edição, se houver, não foi lida)
- 🔴 **Tokens na URL (`implicit`):** `access_token` e `refresh_token` no `#hash` ao entrar pelo portal; ficam no histórico do navegador até o cliente limpar a URL. 🟡 (o comportamento de limpeza do `supabase-js` não foi executado)
- 🟡 **`isRecoverySession` volátil:** qualquer evento depois do `PASSWORD_RECOVERY` o zera; um `TOKEN_REFRESHED` com o formulário aberto esconde o formulário ("Link … inválido"). 🟡 (`auth-context.tsx:152`; não executado)
- 🟡 **Disputa de navegação no login:** o efeito de `LoginPage`, o `__root` e a chamada direta de `navigate` podem agir quase juntos; o destino final depende da ordem. 🟡
- 🟡 **`refreshProfile` sem chamador:** papéis alterados por um admin só chegam ao usuário no próximo login, recarga ou troca de usuário. 🟡 (busca por `refreshProfile` em `src`; não conferi testes e `admin`)
- 🟡 **`getUser` na abertura:** além de `getSession`, vai ao servidor; com rede lenta, o limite de 8 s derruba uma sessão válida para "sem sessão". 🟡
- 🟡 **Mesmo texto para "e-mail não confirmado" e senha errada** (`supabase-error.ts:25-31`). 🟢
- 🟡 **Duas rotas de recuperação:** o diálogo do login e `/forgot-password` (inalcançável sem sessão) duplicam texto e lógica. 🟢
- 🟡 **`hasRole("admin")` não implícito:** cada tela lista `admin`; um `AccessGuard` sem `admin` bloqueia o administrador (o menu, por sua vez, o inclui em tudo). 🟢
- 🟡 **Menu e guardas independentes:** duas listas de papéis por rota (menu e `AccessGuard`) divergem (`/approval`, `/movimentacoes`, `/logs`, `/analytics`). 🟡
- 🟡 **`assertIsAdmin` duplicado** em `admin/server.ts` e `gestor/api.ts`. 🟢
- 🟡 **Chave de rastro e URL do portal fixas no pacote do navegador**, enviando e-mail e nome a um endereço escrito no código. 🟢
- 🟡 **Sem limite de taxa ou cache** em `verifyAccessToken`: cada chamada faz uma requisição ao GoTrue. 🟢
- 🟡 **Duas migrações `004`** com tipos diferentes para `approval_tier` (`integer` e `smallint`) e nomes diferentes de política; o estado em produção pode divergir do repositório (ADR-016). 🟡
- 🔴 **Testes:** só `AuthProvider` (quatro casos); nada em `AccessGuard`, login, recuperação, menu, `verifyAccessToken` nem nas funções e políticas SQL. 🟢
- 🔴 **Cobertura:** não li `lib/version-check.ts`, a rota `index.tsx`, `admin/client.ts`, a tela `/admin`, `003`, `032` e `034` além do cabeçalho, a edge function `sso-proxy` nem a `track-activity` do portal (outro projeto).
