# autenticacao-e-papeis, Tarefas de Implementação

> Sequência executável para reimplementar a unit Autenticação e Papéis a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.
> As telas de administração de usuários e papéis são da unit `administracao`; a ciência do gestor, de `gestor-departamento`.

## Pré-requisitos

- [ ] Projeto Supabase com Auth (e-mail e senha) e Postgres, com o esquema `private`
- [ ] Variáveis: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (servidor), `VITE_TRACK_ACTIVITY_KEY` (opcional)
- [ ] Tabelas `requisitions`, `audit_logs` (para as políticas e o gatilho de ator) e a função `set_updated_at`
- [ ] Portal `vpsistema.com` com a edge function `sso-proxy` apontando para este projeto (fora do repositório) e a função `track-activity`
- [ ] Rotas: `@tanstack/react-router` com `createRootRoute` e `createFileRoute`
- [ ] Arquivos estáticos `/boot-video.mp4` e `/logo-vp.png`
- [ ] `lib/version-check` (`startVersionCheck`, `formatBuildTimeShort`) e `lib/build-info.generated` (`BUILD_TIME`)
- [ ] Componentes de UI: `Card`, `Input`, `Button`, `Label`, `Dialog`, `Sidebar`, `Toaster` (`sonner`)

## Tarefas

### Banco

- [ ] T-01, Tipo `app_role` (`admin`, `solicitante`, `comprador`, `aprovador`, `almoxarife`) e depois `cotador` e `expedicao`, cada um em migração própria (`ALTER TYPE … ADD VALUE` não roda na mesma transação que usa o valor)
  - Origem no legado: `database/001_initial_schema.sql:45-53`, `032_cotador_role.sql`, `034_expedicao_role.sql`
  - Critério de pronto: os sete valores existem; a RLS que os usa fica em migração posterior (`033`)
  - Confiança: 🟢

- [ ] T-02, Tabelas `profiles` (`id` = `auth.users.id` com `ON DELETE CASCADE`, `full_name`, `department`, `email`, datas) e `user_roles` (`user_id` com `ON DELETE CASCADE`, `role`, `UNIQUE (user_id, role)`), mais a coluna `approval_tier` (1 a 3) e os gatilhos de `updated_at`
  - Origem no legado: `001:57-70`, `004_approval_tiers_and_admin.sql`, `004_user_roles_tier_settings.sql`
  - Critério de pronto: não existe linha duplicada de papel por usuário; `approval_tier` fora de 1 a 3 é recusado
  - Confiança: 🟢 (a restrição `UNIQUE` foi inferida do `on conflict (user_id, role)` de `handle_new_user`, não lida em `001` nesta passada) 🟡

- [ ] T-03, Funções `private.has_role`, `private.has_any_role` e `private.can_view_requisition` (`SECURITY DEFINER`, `STABLE`, `search_path = public, private`, `EXECUTE` para `authenticated`), na versão da `033` (inclui `cotador`)
  - Origem no legado: `002:44-95`, `033:8-27`
  - Critério de pronto: criador e requisitante veem o próprio ticket; `admin`, `comprador`, `cotador`, `aprovador` e `almoxarife` veem todos; `solicitante` e `expedicao` só os próprios
  - Confiança: 🟢

- [ ] T-04, Função `private.can_approve_level(nível)` (`admin` ou `aprovador` com `approval_tier` maior ou igual)
  - Origem no legado: `004_approval_tiers_and_admin.sql:5-23`
  - Critério de pronto: aprovador de alçada 2 passa nos níveis 1 e 2, não no 3; `admin` passa em todos
  - Confiança: 🟢

- [ ] T-05, Gatilho `on_auth_user_created` e função `handle_new_user`: criar ou atualizar o perfil (`full_name` do metadado, senão e-mail; `department`; `email`) e dar o papel `solicitante`
  - Origem no legado: `002:97-124`, `001` (gatilho)
  - Critério de pronto: um usuário novo no Auth ganha perfil e `solicitante`; repetir o evento não duplica o papel
  - Confiança: 🟢

- [ ] T-06, Função e gatilho `set_audit_actor` em `audit_logs` (`actor_id` e `actor_name` quando nulos)
  - Origem no legado: `002:126-151`
  - Critério de pronto: inserir em `audit_logs` sem ator grava o `auth.uid()` e o nome do perfil
  - Confiança: 🟢

- [ ] T-07, Padrões `auth.uid()` nas colunas de responsável: `requisitions.created_by` e `requester_profile_id`, `quotations.buyer_id`, `purchases.buyer_id`, `receipts.received_by`
  - Origem no legado: `002:29-42`
  - Critério de pronto: `INSERT` sem a coluna grava o usuário da sessão
  - Confiança: 🟢

- [ ] T-08, Concessões e políticas de `profiles` (`SELECT` e `UPDATE` do próprio ou `admin`) e `user_roles` (`SELECT` do próprio ou `admin`; escrita só `admin`); revogar tudo de `anon`
  - Origem no legado: `002:1-27`, `:153-200`
  - Critério de pronto: usuário comum lê o próprio papel e não o de outros; só `admin` concede ou retira papéis
  - Confiança: 🟢

- [ ] T-09, Políticas de `requisitions` por papel (leitura por `can_view_requisition`; inserção por qualquer autenticado; atualização por dono, comprador, aprovador, almoxarife e cotador), e `audit_logs` (inserção por autenticado, leitura por política própria)
  - Origem no legado: `002:202-264`, `005`, `033:29-40`
  - Critério de pronto: as atualizações seguem os estados de cada papel; a unit de cada etapa confere os seus
  - Confiança: 🟢

### Cliente e servidor

- [ ] T-10, Cliente Supabase do navegador com `persistSession`, `autoRefreshToken`, `detectSessionInUrl` e `flowType: "implicit"`, lendo URL e chave pública do ambiente; falta de variável lança erro ao importar
  - Origem no legado: `src/lib/supabase-browser.ts`, `src/lib/env.ts:15-30`
  - Critério de pronto: entrar com `#access_token=…&refresh_token=…` abre a sessão sem passar por `/login`
  - Confiança: 🟢

- [ ] T-11, `verifyAccessToken(token)`: `GET <url>/auth/v1/user` com `apikey` e `Authorization: Bearer`; devolver o `id`; erro ou ausência de `id` lança "Sessão inválida ou expirada. Faça login novamente."
  - Origem no legado: `src/lib/server-auth.ts`
  - Critério de pronto: token válido devolve o `id`; token expirado ou inventado lança
  - Confiança: 🟢

- [ ] T-12, `friendlySupabaseError`: tradução de erros de RLS, duplicidade, chave estrangeira, não nulo, JWT e credenciais
  - Origem no legado: `src/lib/supabase-error.ts`
  - Critério de pronto: cada família de erro devolve a mensagem em português; vazio cai em texto genérico
  - Confiança: 🟢

### Contexto de autenticação

- [ ] T-13, `AuthProvider`: abertura com `getSession` e `getUser` em corrida com limite de 8 s; carga paralela de `profiles` e `user_roles`; queda para "sem sessão" em erro ou limite; `isLoading` desligado no `finally`
  - Origem no legado: `src/features/auth/auth-context.tsx:76-141`
  - Critério de pronto: sem resposta em 8 s o app segue sem sessão; erro de leitura de papéis deixa a sessão com `roles = []`
  - Confiança: 🟢

- [ ] T-14, Assinatura de `onAuthStateChange`: ignorar revalidação do mesmo usuário já carregado; zerar tudo sem usuário; para usuário novo, ligar `isLoading`, carregar e descartar resultado obsoleto (`pendingUserIdRef`); em erro, não marcar o usuário como carregado
  - Origem no legado: `auth-context.tsx:149-191`
  - Critério de pronto: `SIGNED_IN` e `TOKEN_REFRESHED` do mesmo usuário não ligam `isLoading`; login de outro usuário liga; `SIGNED_OUT` zera; falha seguida de novo evento recarrega
  - Confiança: 🟢

- [ ] T-15, Valor do contexto: `approvalTier` (maior alçada de `aprovador`), `hasRole`, `signInWithPassword`, `signOut`, `resetPasswordForEmail`, `updatePassword`, `refreshProfile`, `isRecoverySession` (URL `type=recovery` mais evento `PASSWORD_RECOVERY`); `useAuth` lança fora do provedor
  - Origem no legado: `auth-context.tsx:91-105`, `:143-152`, `:199-254`
  - Critério de pronto: cada função repassa o erro do Supabase; `useAuth` fora do provedor lança a mensagem
  - Confiança: 🟢

### Telas e navegação

- [ ] T-16, `AccessGuard`: passa com ao menos um dos papéis; senão, cartão "Acesso restrito" ("Seu perfil não possui permissão para acessar esta área do sistema.") sem redirecionar
  - Origem no legado: `src/components/access-guard.tsx`
  - Critério de pronto: usuário sem papel da lista vê o cartão; com papel vê o conteúdo
  - Confiança: 🟢

- [ ] T-17, `ProtectedApp`: tela de abertura (vídeo, saída por fim, erro ou 12 s), lista de rotas públicas (`/login`, `/reset-password`, `/pedido-comando/*`, `/aprovar/*`), redirecionamento sem sessão para `/login?redirect=<href>`, de `/login` com sessão para `/`, e a casca com menu
  - Origem no legado: `src/routes/__root.tsx:101-196`
  - Critério de pronto: `/approval?req=abc` sem sessão leva a `/login` com o destino completo; rota pública abre sem sessão
  - Confiança: 🟢

- [ ] T-18, Rastro de acesso: `trackEnter` uma vez por e-mail e nome e `trackExit` em `pagehide`
  - Origem no legado: `__root.tsx:119-132`, `src/lib/track-activity.ts`
  - Critério de pronto: sem a chave ou sem `sessionStorage` nada acontece; com ambos, `enter` sai por `fetch` e `exit` por `sendBeacon`
  - Confiança: 🟢

- [ ] T-19, Tela `/login`: e-mail e senha, validação de preenchimento, mensagem de sucesso, navegação ao `redirect` (padrão `/`), diálogo "Esqueci minha senha" com mensagem neutra
  - Origem no legado: `src/routes/login.tsx`
  - Critério de pronto: campos em branco mostram "Informe email e senha para entrar."; erro de credencial mostra a mensagem amigável
  - Confiança: 🟢

- [ ] T-20, Telas `/reset-password` (formulário só com sessão de recuperação; 8 caracteres; confirmação; encerra a sessão ao final) e `/forgot-password`
  - Origem no legado: `src/routes/reset-password.tsx`, `forgot-password.tsx`
  - Critério de pronto: senha curta e confirmação diferente são recusadas; sem sessão de recuperação aparece o aviso
  - Confiança: 🟢

- [ ] T-21, Menu lateral por papel: módulos para quem tem algum papel; fluxos, sistema e integrações por papel; rodapé com nome (ou nome montado do e-mail), papéis, "Sair" e hora da última atualização
  - Origem no legado: `src/components/app-sidebar.tsx`
  - Critério de pronto: cada papel vê só os itens da RN-19 e RN-20
  - Confiança: 🟢

### Testes

- [ ] T-22, Manter os quatro testes do `AuthProvider` (revalidação, outro usuário, nova tentativa, `SIGNED_OUT`)
  - Origem no legado: `src/features/auth/__tests__/auth-context.test.tsx`
  - Critério de pronto: os quatro passam
  - Confiança: 🟢

- [ ] T-23, Testes de `AccessGuard`, do redirecionamento de `ProtectedApp` (com e sem sessão, rota pública, destino preservado), do login e da recuperação de senha
  - Origem no legado: não existe (lacuna 18)
  - Critério de pronto: os cenários Gherkin do `requirements.md` passam
  - Confiança: 🔴

- [ ] T-24, Testes de `verifyAccessToken` (resposta boa, ruim e sem `id`) e de `friendlySupabaseError`
  - Origem no legado: não existe
  - Critério de pronto: cada ramo coberto, com `fetch` simulado
  - Confiança: 🔴

- [ ] T-25, Testes de SQL das funções de papel e das políticas (`has_role`, `can_view_requisition`, `can_approve_level`, `handle_new_user`, `user_roles` só `admin`)
  - Origem no legado: não existe
  - Critério de pronto: cada papel vê e grava só o que as regras RN-34 a RN-36 permitem
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-26 **(correção)**, Validar o parâmetro `redirect` do login (aceitar só caminho interno que comece com `/` e não com `//`)
  - Origem no legado: `login.tsx:19-24`, `:39`, `:56` (lacuna 3)
  - Critério de pronto: `?redirect=https://externo.com` cai em `/`
  - Confiança: 🟡

- [ ] T-27 **(correção)**, Tirar a tela de abertura das rotas públicas ou encurtá-la (e decidir se o vídeo continua)
  - Origem no legado: `__root.tsx:113-117`, `:134-160` (lacuna 1)
  - Critério de pronto: `/aprovar/<token>` aparece assim que a sessão resolver, sem esperar o vídeo
  - Confiança: 🔴

- [ ] T-28 **(correção)**, Tornar `/forgot-password` pública ou remover a rota
  - Origem no legado: `__root.tsx:162-166`, `forgot-password.tsx` (lacuna 2)
  - Critério de pronto: um visitante sem sessão alcança a recuperação, ou a rota some e só o diálogo do login permanece
  - Confiança: 🟡

- [ ] T-29 **(correção)**, Fixar o estado de recuperação: guardar `isRecoverySession` até a troca da senha, sem zerá-lo em outros eventos
  - Origem no legado: `auth-context.tsx:143-152` (lacuna 4)
  - Critério de pronto: um `TOKEN_REFRESHED` com o formulário aberto não o esconde
  - Confiança: 🟡

- [ ] T-30 **(correção)**, Limitar as colunas que o usuário pode alterar no próprio perfil (por exemplo `department` e `email` só pelo `admin`) com política ou gatilho
  - Origem no legado: `002:173-184` (lacuna 10)
  - Critério de pronto: usuário comum atualiza `full_name`, mas não `department` nem `email`
  - Confiança: 🔴

- [ ] T-31 **(correção)**, Exigir token e papel nas server functions que hoje só validam a identidade (`analytics`, `logs`, `requisitions`) ou nenhuma, usando um verificador único de papel no lugar dos `assertIsAdmin` duplicados
  - Origem no legado: `analytics/api.ts`, `logs/api.ts`, `requisitions/api.ts`, `admin/server.ts:7-14`, `gestor/api.ts:54` e `permissions.md` (lacuna 12 e riscos do `design.md`)
  - Critério de pronto: chamada sem papel exigido é recusada; existe um só ponto de checagem
  - Confiança: 🔴

- [ ] T-32 **(correção)**, Distinguir "e-mail não confirmado" de senha errada na mensagem de login
  - Origem no legado: `supabase-error.ts:25-31` (lacuna 11)
  - Critério de pronto: conta não confirmada vê instrução de confirmação
  - Confiança: 🟡

- [ ] T-33 **(melhoria)**, Atualizar papéis em sessão aberta (chamar `refreshProfile` periodicamente, ao voltar à aba, ou receber mudança por tempo real) e mostrar aviso quando a leitura de papéis falhar
  - Origem no legado: `auth-context.tsx:91-105`, `:185-187` (lacuna 14, `refreshProfile` sem chamador)
  - Critério de pronto: papel concedido por um admin aparece sem novo login; a falha de leitura gera mensagem visível
  - Confiança: 🔴

- [ ] T-34 **(melhoria)**, Migrar o SSO do portal para um fluxo que não deixe tokens na URL (`pkce` ou troca de código no servidor)
  - Origem no legado: `supabase-browser.ts:6-22` (lacuna 5)
  - Critério de pronto: nenhum `access_token` fica no `#hash` ou no histórico
  - Confiança: 🔴

- [ ] T-35 **(melhoria)**, Unificar menu e guardas numa única tabela rota-papéis, e decidir os atalhos para `/movimentacoes` e a rota `/approval` do gestor
  - Origem no legado: `app-sidebar.tsx:90-109`, `purchasing.tsx:407`, `receipt.tsx:381` (lacunas 7 e 8)
  - Critério de pronto: menu, guarda e atalhos leem a mesma tabela
  - Confiança: 🔴

- [ ] T-36 **(melhoria)**, Resolver as migrações `004` duplicadas (tipo e nome de políticas) e conferir o estado de produção
  - Origem no legado: `004_approval_tiers_and_admin.sql`, `004_user_roles_tier_settings.sql` (lacuna 16, ADR-016)
  - Critério de pronto: uma só definição de `approval_tier`; o repositório reflete o banco
  - Confiança: 🔴

- [ ] T-37 **(melhoria)**, Registrar eventos de autenticação e de recusa por papel (tentativas de login, token inválido, acesso negado) fora do navegador
  - Origem no legado: observabilidade do `design.md`
  - Critério de pronto: recusas deixam rastro consultável
  - Confiança: 🔴

## Ordem sugerida

1. Banco: T-01 a T-09.
2. Cliente e servidor: T-10 a T-12.
3. Contexto de autenticação: T-13 a T-15.
4. Telas e navegação: T-16 a T-21.
5. Testes: T-22 a T-25.
6. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-26 a T-37.

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1: vídeo sobre rotas públicas | T-17, T-27 |
| 2: `/forgot-password` inalcançável | T-20, T-28 |
| 3: `redirect` sem validação | T-19, T-26 |
| 4: `isRecoverySession` volátil | T-15, T-29 |
| 5: tokens na URL (`implicit`) | T-10, T-34 |
| 6: chave de rastro no pacote, e-mail e nome enviados ao portal | T-18 |
| 7, 8, 9: papéis sem tela, menu versus guardas, `admin` não implícito | T-16, T-21, T-35 |
| 10: autoedição do perfil | T-08, T-30 |
| 11: "e-mail não confirmado" | T-12, T-32 |
| 12: segregação de funções | T-09 |
| 13: verificação de token sem cache | T-11, T-31 |
| 14: sessão sem papel | T-13, T-33 |
| 15: contas inativas | T-13 |
| 16: estado de produção e `004` duplicadas | T-02, T-36 |
