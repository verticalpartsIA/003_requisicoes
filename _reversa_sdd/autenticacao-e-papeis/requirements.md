# autenticacao-e-papeis

> Spec `requirements.md` da unit **Autenticação e Papéis** (sessão Supabase, perfil e papéis, guarda de rotas, login, recuperação de senha, entrada por SSO do portal, verificação de token nas server functions e rastro de acesso).
> Fontes lidas: `src/features/auth/auth-context.tsx` (254 linhas) e seu teste, `src/components/access-guard.tsx`, `src/lib/supabase-browser.ts`, `src/lib/server-auth.ts`, `src/lib/env.ts`, `src/lib/supabase-error.ts`, `src/lib/track-activity.ts`, `src/routes/__root.tsx`, `login.tsx`, `forgot-password.tsx`, `reset-password.tsx`, `src/components/app-sidebar.tsx`, `database/001` (`:1-70`, tipos e tabelas), `002` (`:1-225`, funções, gatilhos e políticas), `004` (as duas), `005`, `032`/`034` (por cabeçalho), `033`, e de `admin/server.ts` as linhas `:1-60`.
> Fora do escopo (outras units): telas de administração de usuários (`administracao`), ciência do gestor (`gestor-departamento`), o painel de cada fluxo (cada unit cita o seu `AccessGuard`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

O acesso é por **conta Supabase Auth** (e-mail e senha, ou entrada pelo portal `vpsistema.com` por link mágico) e por **papéis** guardados em `user_roles`. O navegador abre a sessão, carrega o perfil e os papéis, e decide o que mostrar. O que **realmente** protege os dados é a RLS do banco, que consulta os mesmos papéis por funções `SECURITY DEFINER` (`has_role`, `has_any_role`, `can_view_requisition`). A tela esconde e avisa; o banco impõe. 🟢

Há sete papéis: `admin`, `solicitante`, `comprador`, `cotador`, `aprovador` (com alçada de 1 a 3), `almoxarife` e `expedicao`. Um usuário pode acumular papéis; todo usuário novo ganha `solicitante` automaticamente. 🟢

## Responsabilidades

- Abrir, manter e encerrar a sessão (login, renovação do token, sair) e mantê-la entre abas e recargas. 🟢
- Carregar o perfil (`profiles`) e os papéis (`user_roles`, com `approval_tier`) do usuário e expô-los a todo o app (`useAuth`). 🟢
- Barrar rotas e blocos de tela por papel (`AccessGuard`) e adaptar o menu lateral ao papel. 🟢
- Redirecionar quem não tem sessão para `/login` guardando o destino (inclusive o `?req=` dos links de WhatsApp) e devolver o usuário a ele depois. 🟢
- Recuperar a senha por e-mail (`/login` e `/reset-password`). 🟢
- Aceitar a entrada vinda do portal por link mágico (token no `#hash` da URL). 🟢
- Resolver, no servidor, **quem** chama uma server function a partir do token (`verifyAccessToken`). 🟢
- Criar o perfil e o papel `solicitante` de todo usuário novo no banco (`handle_new_user`). 🟢
- Informar o acesso ao portal (`trackEnter`/`trackExit`). 🟢

## Regras de Negócio

### Sessão

- **RN-01** — O cliente Supabase do navegador persiste a sessão, renova o token sozinho e **detecta a sessão na URL**, no fluxo `implicit` (não `pkce`). O fluxo implícito é obrigatório para o SSO: o portal redireciona com `#access_token=…&refresh_token=…`, que o modo `pkce` ignoraria, deixando o usuário preso em `/login`. 🟢 (`supabase-browser.ts:6-22`)
- **RN-02** — Ao abrir o app, o `AuthProvider` pede a sessão e o usuário ao Supabase com um **limite de 8 segundos**; estourado o limite, ou em erro de rede, o app segue **sem sessão** e o usuário cai em `/login`, mesmo que haja uma sessão salva. 🟢 (`auth-context.tsx:107-139`)
- **RN-03** — Com usuário, o perfil e os papéis são lidos juntos (`profiles` e `user_roles`); falha em qualquer um dos dois lança erro. Se a leitura falhar na abertura, o usuário fica **com sessão e sem papéis** (lista vazia) e o `loadedUserIdRef` fica nulo para que o próximo evento tente de novo. 🟢 (`:53-74`, `:134-138`, `:185-187`; teste "se a busca de perfil falhar…")
- **RN-04** — **O mesmo usuário não é recarregado:** eventos `SIGNED_IN` (ao voltar à aba) e `TOKEN_REFRESHED` de um usuário cujo perfil já foi carregado só atualizam a sessão; **não** ligam `isLoading`, para não trocar o app pela tela de boot e desmontar formulários em preenchimento. 🟢 (`:154-161`; teste)
- **RN-05** — Login de **outro** usuário na mesma aba recarrega perfil e papéis com `isLoading` ligado; resultado de uma busca obsoleta (outro usuário mais novo) é descartado (`pendingUserIdRef`). 🟢 (`:173-190`; teste)
- **RN-06** — Sem sessão (`SIGNED_OUT` ou nula), perfil, papéis e alçada são zerados na hora. 🟢 (`:163-171`; teste)
- **RN-07** — `isRecoverySession` vale `true` se a URL traz `type=recovery` (no `#hash` ou na busca) na abertura, e a cada evento de autenticação passa a valer `event === "PASSWORD_RECOVERY"` — ou seja, **qualquer outro evento depois zera o indicador**. 🟢 (`:143-152`)
- **RN-08** — A alçada do usuário (`approvalTier`) é o **maior** `approval_tier` entre as suas linhas de `aprovador`, ou `null`. 🟢 (`:199-209`)
- **RN-09** — `hasRole(role)` só confere a lista de papéis: **`admin` não implica os demais**; cada tela que quer admitir o `admin` precisa listá-lo. 🟢 (`:230`, `access-guard.tsx:14`)
- **RN-10** — Sair (`signOut`) devolve erro ao chamador; o menu mostra "Sessão encerrada com sucesso." ou o erro. O redirecionamento a `/login` vem do `__root` ao perder a sessão. 🟢 (`:225-228`, `app-sidebar.tsx:111-118`)

### Guarda de rotas e tela de abertura

- **RN-11** — **Rotas públicas** (sem sessão): `/login`, `/reset-password`, `/pedido-comando/<token>` e `/aprovar/<token>`. Qualquer outra sem sessão leva a `/login?redirect=<caminho e busca>`. 🟢 (`__root.tsx:162-170`)
- **RN-12** — Com sessão, `/login` redireciona a `/`. 🟢 (`:172-174`)
- **RN-13** — **A tela de abertura com vídeo vale para todas as rotas, públicas inclusive:** o app só aparece depois que `isLoading` termina **e** o vídeo `/boot-video.mp4` acaba (ou dá erro, ou passam 12 segundos). Isso atrasa até a página do link de aprovação do celular. 🟢 (`:113-117`, `:134-160`)
- **RN-14** — `/forgot-password` **não** está na lista pública: quem não tem sessão é mandado a `/login`, onde existe o mesmo recurso em um diálogo. A rota só abre para quem já está logado. 🟢 (`__root.tsx:162-166`, `forgot-password.tsx`)
- **RN-15** — O `AccessGuard` recebe uma lista de papéis; passa quem tem **ao menos um**. Quem não passa vê o cartão "Acesso restrito" ("Seu perfil não possui permissão para acessar esta área do sistema."); **não** é redirecionado. 🟢 (`access-guard.tsx`)
- **RN-16** — O `AccessGuard` é **só experiência de uso**: o conteúdo da rota já foi baixado no pacote do navegador, e quem manda nos dados é a RLS. 🟢 (arquitetura)
- **RN-17** — O rastro de acesso (`trackEnter`) dispara **uma vez** por e-mail e nome resolvidos e `trackExit` em `pagehide`. 🟢 (`__root.tsx:119-132`)

### Menu lateral

- **RN-18** — Os módulos M1 a M7 aparecem para **qualquer** usuário com pelo menos um papel. 🟢 (`app-sidebar.tsx:90`)
- **RN-19** — Fluxos: `admin` vê todos; `/quoting` para `comprador` ou `cotador`; `/purchasing` para `comprador`; `/approval` para `aprovador`; `/receipt` para `almoxarife`. Nenhum item para `solicitante` nem `expedicao`. 🟢 (`:91-98`)
- **RN-20** — Sistema: Dashboard para todos; Analytics para `admin`, `comprador` ou `aprovador`; Monitor SLA, Movimentações e Admin só para `admin`. Integração "Estoque Omie" para `admin`, `comprador` ou `almoxarife`. 🟢 (`:99-109`)
- **RN-21** — O **menu não esconde o acesso** a quem chega pela URL ou por atalhos de tela: as telas V4 e V5 têm um atalho para `/movimentacoes`, que o menu reserva ao `admin`; o gestor de departamento decide em `/approval` mesmo sem o papel `aprovador`, e o menu não mostra a rota a ele. 🟡 (`purchasing.tsx:407`, `receipt.tsx:381`, `permissions.md`)
- **RN-22** — O rodapé mostra o nome do perfil (ou o nome montado a partir do e-mail, nunca o e-mail cru), os papéis separados por " • " ou "Sem papel definido", o botão "Sair" e a hora da última atualização do pacote. 🟢 (`:67-78`, `:175-201`)

### Login e recuperação

- **RN-23** — O login exige e-mail e senha preenchidos ("Informe email e senha para entrar."); o e-mail é aparado e a senha **não**. Falhas passam por `friendlySupabaseError`: credenciais inválidas **e "e-mail não confirmado"** viram "E-mail ou senha incorretos. Verifique seus dados." 🟢 (`login.tsx:43-62`, `supabase-error.ts:25-31`)
- **RN-24** — Depois de entrar, vai para o parâmetro `redirect` (padrão `/`). O parâmetro é **qualquer texto** da URL e é passado como `href` à navegação, sem checar que seja um caminho interno. 🟢 (`login.tsx:19-24`, `:39`, `:56`)
- **RN-25** — "Esqueci minha senha": o diálogo pede o e-mail (herda o digitado), envia o link com retorno a `<origem>/reset-password` e responde **sempre** "Se o email existir, enviaremos um link de recuperação." (não revela se a conta existe); erro de envio mostra a mensagem. 🟢 (`login.tsx:64-86`)
- **RN-26** — `/forgot-password` repete o recurso numa página, com a confirmação "E-mail enviado!". 🟢
- **RN-27** — `/reset-password` só mostra o formulário se **há sessão e `isRecoverySession`**; senão avisa "Link de recuperação inválido ou expirado." e oferece voltar ao login. 🟢 (`reset-password.tsx:22-26`, `:55`, `:75-83`)
- **RN-28** — A nova senha tem **no mínimo 8 caracteres** (medido depois de `trim`, mas **enviado sem `trim`**) e precisa ser igual à confirmação; só isso, sem regra de força. Em sucesso, **encerra a sessão** e leva ao login com "Senha atualizada com sucesso. Faça login com a nova senha." 🟢 (`:28-53`)

### Servidor

- **RN-29** — As server functions rodam com a chave de serviço (sem RLS); por isso o **identificador de quem chama não vem do corpo**: o token de acesso vai no corpo do `POST`, e `verifyAccessToken` o valida no GoTrue (`GET /auth/v1/user` com a chave pública) e devolve o `id`; resposta ruim ou sem `id` lança "Sessão inválida ou expirada. Faça login novamente." 🟢 (`server-auth.ts`)
- **RN-30** — `verifyAccessToken` é usado em `admin/server.ts` (com checagem de admin), `gestor/api.ts` (com checagens de admin e de decisão), `analytics/api.ts` e `logs/api.ts` (só a identidade, **sem papel**) e `requisitions/api.ts`. A checagem de admin (`assertIsAdmin`) existe **duplicada** em `admin/server.ts` e `gestor/api.ts`. 🟢 (busca em `src`)
- **RN-31** — Não há cache da validação: cada chamada faz uma ida ao GoTrue. 🟢
- **RN-32** — Chaves e URLs vêm do ambiente: `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` (obrigatórias, **lançam erro ao importar** o cliente do navegador se faltarem), `SUPABASE_SERVICE_ROLE_KEY` (servidor). 🟢 (`env.ts:15-37`, `supabase-browser.ts:4`)

### Banco

- **RN-33** — Novo usuário em `auth.users` dispara `handle_new_user`: cria (ou atualiza) o perfil com `full_name` (do metadado, senão o e-mail), `department` e `email`, e dá o papel **`solicitante`**. 🟢 (`002:97-124`, gatilho `on_auth_user_created` em `001`)
- **RN-34** — `has_role`, `has_any_role` e `can_view_requisition` são `SECURITY DEFINER`, `STABLE`, com `search_path` fixo e `EXECUTE` para `authenticated`. 🟢 (`002:44-95`)
- **RN-35** — Visibilidade de requisição: o criador, o requisitante ou quem tem `admin`, `comprador`, `cotador`, `aprovador` ou `almoxarife`. **`solicitante` (de outros tickets) e `expedicao` só veem os próprios.** 🟢 (`033:8-27`)
- **RN-36** — `profiles`: ler e atualizar o próprio ou, se `admin`, qualquer um. `user_roles`: ler o próprio ou, se `admin`; **gravar só `admin`**. 🟢 (`002:164-200`)
- **RN-37** — O trigger `audit_logs_set_actor` preenche `actor_id` (`auth.uid()`) e `actor_name` (nome do perfil) quando nulos. 🟢 (`002:126-151`)
- **RN-38** — Colunas de responsável com padrão `auth.uid()`: `requisitions.created_by` e `requester_profile_id`, `quotations.buyer_id`, `purchases.buyer_id` e **`receipts.received_by`**. 🟢 (`002:29-42`)
- **RN-39** — A alçada por valor (`approval_tier`, `can_approve_level`) vem da `004` e é consumida pela unit `aprovacao`; esta unit só a carrega e a guarda. 🟢
- **RN-40** — Papéis novos entraram por **migração própria** (`ALTER TYPE … ADD VALUE`): `cotador` (`032`, RLS na `033`) e `expedicao` (`034`); o tipo original tinha cinco. 🟢

### Rastro de acesso ao portal

- **RN-41** — `trackEnter` e `trackExit` enviam à função pública `track-activity` do portal (URL fixa no código): aplicação `vprequisicoes`, tipo `enter`/`exit`, e-mail, nome, um identificador de sessão (`sessionStorage`) e a chave `VITE_TRACK_ACTIVITY_KEY`. Sem a chave, é um não-fazer silencioso; falha de rede é ignorada. `exit` usa `sendBeacon`. 🟢 (`track-activity.ts`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Entrar com e-mail e senha e manter a sessão | Must | RN-01, RN-23 |
| RF-02 | Carregar perfil, papéis e alçada para todo o app | Must | RN-03, RN-08 |
| RF-03 | Não desmontar o app ao revalidar a mesma sessão | Must | RN-04 |
| RF-04 | Barrar rotas por papel e adaptar o menu | Must | RN-15, RN-18 a RN-20 |
| RF-05 | Redirecionar quem não tem sessão e voltar ao destino | Must | RN-11, RN-12, RN-24 |
| RF-06 | Recuperar a senha por e-mail | Should | RN-25 a RN-28 |
| RF-07 | Entrar pelo portal com link mágico | Must | RN-01 |
| RF-08 | Identificar o chamador das server functions | Must | RN-29, RN-30 |
| RF-09 | Criar perfil e papel `solicitante` em todo usuário novo | Must | RN-33 |
| RF-10 | Impor visibilidade e escrita no banco por papel | Must | RN-34 a RN-36 |
| RF-11 | Registrar entrada e saída no portal | Could | RN-41 |
| RF-12 | Mostrar tela de abertura | Could | RN-13 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | O guarda de rotas e o menu são só de interface; a proteção real é a RLS | `access-guard.tsx`, `002:44-95`, `:164-352` | 🟢 |
| Segurança | Funções de papel `SECURITY DEFINER` com `search_path` fixo, sem execução para `anon` | `002:44-95` | 🟢 |
| Segurança | Identidade nas server functions só confiável depois de validada no GoTrue | `server-auth.ts` | 🟢 |
| Segurança | **Várias server functions de outras units não validam o token nem o papel** (matriz de permissões, seção 4) | `permissions.md` | 🟢 |
| Segurança | Fluxo `implicit` deixa `access_token` e `refresh_token` na URL (histórico, registros de acesso do servidor) | `supabase-browser.ts` | 🟢 |
| Segurança | A chave de rastro `VITE_TRACK_ACTIVITY_KEY` vai no pacote do navegador (qualquer um a lê) | `track-activity.ts:26-36` | 🟢 |
| Privacidade | E-mail e nome do usuário saem para o portal a cada entrada e saída | `track-activity.ts:56-100` | 🟢 |
| Disponibilidade | Falta de `VITE_SUPABASE_*` derruba o app inteiro ao importar o cliente | `supabase-browser.ts:4`, `env.ts` | 🟢 |
| Resiliência | Abertura sem sessão após 8 s sem resposta; nova tentativa de perfil no próximo evento | `auth-context.tsx:112-138`, `:185-187` | 🟢 |
| Desempenho | Perfil e papéis lidos em paralelo; sem recarga na revalidação | `:54-62`, `:159-161` | 🟢 |
| Usabilidade | Destino preservado no redirecionamento de login, inclusive a busca | `__root.tsx:109-111`, `:168-169` | 🟢 |
| Usabilidade | Tela de abertura de até 12 s mesmo com a sessão pronta | `__root.tsx:113-117` | 🟢 |
| Testabilidade | `AuthProvider` com quatro testes de revalidação e perda de sessão | `__tests__/auth-context.test.tsx` | 🟢 |

> Inferido a partir do código. Validar com TI e segurança.

## Critérios de Aceitação

```gherkin
Cenário: Entrar com sucesso
  Dado um usuário com conta
  Quando informa e-mail e senha corretos em "/login"
  Então a sessão é aberta
  E vai para o destino do parâmetro "redirect" (ou "/")

Cenário: Credenciais erradas
  Dado uma senha incorreta
  Quando o usuário tenta entrar
  Então vê "E-mail ou senha incorretos. Verifique seus dados."

Cenário: Campos em branco
  Dado e-mail ou senha em branco
  Quando o usuário clica em "Entrar"
  Então vê "Informe email e senha para entrar."

Cenário: Rota protegida sem sessão
  Dado um visitante sem sessão
  Quando abre "/approval?req=abc"
  Então é levado a "/login" com o destino "/approval?req=abc"
  E, depois de entrar, volta a esse destino

Cenário: Rota pública por token
  Dado um visitante sem sessão
  Quando abre "/aprovar/<token>"
  Então a página abre sem pedir login

Cenário: Voltar à aba
  Dado um usuário com sessão e um formulário preenchido
  Quando volta à aba e o evento "SIGNED_IN" do mesmo usuário é emitido
  Então a sessão é atualizada
  E o app não volta à tela de abertura

Cenário: Troca de usuário
  Dado um usuário logado
  Quando outro usuário entra na mesma aba
  Então perfil e papéis são recarregados com "isLoading" ligado

Cenário: Falha ao ler papéis
  Dado que a leitura de perfil e papéis falha na abertura
  Quando o próximo evento de autenticação chega
  Então o app tenta de novo
  E os papéis aparecem se a leitura der certo

Cenário: Papel insuficiente
  Dado um usuário sem os papéis exigidos pela rota
  Quando abre a rota
  Então vê "Acesso restrito"

Cenário: Recuperar a senha
  Dado um e-mail informado no diálogo de recuperação
  Quando clica em "Enviar link de recuperação"
  Então vê "Se o email existir, enviaremos um link de recuperação."

Cenário: Nova senha curta
  Dado uma sessão de recuperação
  Quando informa uma senha de 6 caracteres
  Então vê "A nova senha precisa ter pelo menos 8 caracteres."

Cenário: Link de recuperação inválido
  Dado um acesso a "/reset-password" sem sessão de recuperação
  Então vê "Link de recuperação inválido ou expirado."

Cenário: Novo usuário
  Dado um usuário criado no Supabase Auth
  Então ganha um perfil e o papel "solicitante"

Cenário: Chamada de servidor com token inválido
  Dado um token expirado
  Quando uma server function com verificação é chamada
  Então vê "Sessão inválida ou expirada. Faça login novamente."
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Sessão, perfil e papéis | Must | Base de todo o app |
| RLS por papel e funções `SECURITY DEFINER` | Must | Única proteção real dos dados |
| Redirecionamento com destino | Must | Links do WhatsApp dependem dele |
| Entrada pelo portal (`implicit`) | Must | SSO em uso |
| `AccessGuard` e menu por papel | Should | Experiência; a segurança vem do banco |
| Verificação de token no servidor | Must | Única forma de saber quem chama |
| Recuperação de senha | Should | Autoatendimento |
| Rastro de acesso | Could | Telemetria do portal |
| Tela de abertura com vídeo | Could | Decorativa |
| `/forgot-password` como rota | Won't | Inalcançável sem sessão |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Vídeo de abertura sobre rotas públicas (RN-13):** a página do link rápido de aprovação e o formulário M7 esperam o vídeo acabar (até 12 s) antes de aparecer. Intencional?
2. **`/forgot-password` inalcançável (RN-14):** só abre logado; o recurso real está no diálogo do login. Remover a rota ou torná-la pública?
3. **Parâmetro `redirect` sem validação (RN-24):** aceita URL externa; risco de redirecionamento aberto depois do login. O comportamento do `navigate({ href })` frente a um endereço absoluto não foi executado aqui.
4. **`isRecoverySession` volátil (RN-07):** um evento como `TOKEN_REFRESHED` durante a troca de senha zera o indicador e faz o formulário sumir ("Link … inválido"). Não executado.
5. **Fluxo `implicit` (RN-01):** tokens na URL. Há plano de migrar o SSO para `pkce` ou para um código trocado no servidor?
6. **Chave de rastro no pacote (RN-41):** `VITE_TRACK_ACTIVITY_KEY` fica visível no navegador; a função do portal valida só essa chave? E-mail e nome saindo para o portal é coberto por política interna?
7. **Papéis sem tela (RN-19):** `solicitante` e `expedicao` não têm item de fluxo nem `AccessGuard` próprio; `expedicao` não enxerga requisições além das próprias (RN-35) e só recebe WhatsApp. Está correto?
8. **Menu versus acesso real (RN-21):** atalhos levam o não-admin a `/movimentacoes`; o gestor de departamento não vê `/approval`. Qual é a regra desejada?
9. **`admin` fora dos papéis implícitos (RN-09):** cada tela precisa listar `admin`; a aprovação não o lista no `AccessGuard` (a matriz de permissões marca "◐" no `/approval`). Esquecimentos viram bloqueio do admin.
10. **Autoedição do perfil (RN-36):** a política deixa o usuário atualizar **qualquer coluna** do próprio perfil (inclusive `department`, que alimenta o escopo do gestor, e `email`). A tela de edição de perfil não foi lida; se houver uma, quais campos expõe?
11. **Erro de "e-mail não confirmado" (RN-23):** exibido como credencial errada; o usuário não sabe que precisa confirmar o e-mail.
12. **Papéis múltiplos e conflito de funções:** o mesmo usuário pode cotar, aprovar, comprar e receber; sem regra de segregação (já citado em `compra`).
13. **Verificação de token sem cache (RN-31):** custo de uma ida ao GoTrue por chamada; nenhum limite de taxa.
14. **Sessão sem papel (RN-03):** o usuário vê "Sem papel definido" e nenhum aviso de que a leitura falhou ou de que falta cadastro.
15. **Contas inativas:** o login não consulta `profiles.active`; o bloqueio é do GoTrue (`ban_duration`, unit `administracao`). Uma sessão já aberta de usuário banido continua válida até o token expirar? Não verificado.
16. **RLS em produção:** várias correções foram aplicadas direto no banco (ADR-016); o repositório não reflete necessariamente o estado real. Em particular, as `004` duplicadas (`004_approval_tiers_and_admin` e `004_user_roles_tier_settings`) disputam a coluna `approval_tier` (`integer` versus `smallint`) e a ordem de execução importa.
17. **Cobertura:** não li `src/features/admin/client.ts` e `server.ts` além de `:1-60`, a tela de administração, `lib/version-check.ts`, a rota `index.tsx`, `002:225-352` fora do que cito, `003`, `032` e `034` além do cabeçalho, nem o código do portal (edge function `sso-proxy`), que está em outro projeto.
18. **Testes:** só há testes do `AuthProvider`; nada cobre `AccessGuard`, `login`, `reset-password`, o menu, `verifyAccessToken` nem as funções SQL de papéis.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/auth/auth-context.tsx` | `AuthProvider`, `useAuth`, `loadProfileAndRoles`, tipos `AppRole`, `RoleAssignment` | 🟢 |
| `src/features/auth/__tests__/auth-context.test.tsx` | 4 testes de revalidação | 🟢 |
| `src/components/access-guard.tsx` | `AccessGuard` | 🟢 |
| `src/lib/supabase-browser.ts` | cliente do navegador (`implicit`) | 🟢 |
| `src/lib/server-auth.ts` | `verifyAccessToken` | 🟢 |
| `src/lib/env.ts` | `getSupabasePublicEnv`, `getSupabaseEnv` | 🟢 |
| `src/lib/supabase-error.ts` | `friendlySupabaseError` | 🟢 |
| `src/lib/track-activity.ts` | `trackEnter`, `trackExit` | 🟢 |
| `src/routes/__root.tsx` | `ProtectedApp`, rotas públicas, tela de abertura | 🟢 |
| `src/routes/login.tsx`, `forgot-password.tsx`, `reset-password.tsx` | telas de entrada e recuperação | 🟢 |
| `src/components/app-sidebar.tsx` | visibilidade do menu por papel | 🟢 |
| `database/001`, `002`, `004` (×2), `005`, `032`, `033`, `034` | papéis, funções, gatilhos e políticas | 🟢 / 🟡 (`032`, `034` por cabeçalho) |
| `src/features/admin/server.ts` | `assertIsAdmin`, uso de `verifyAccessToken` | 🟡 (`:1-60`) |
