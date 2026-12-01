# deploy-e-build

> Spec `requirements.md` da unit **Deploy e build**: como o sistema é compilado, servido e publicado na hospedagem compartilhada da Hostinger (`scripts/build.mjs`, `server.js`, `boot.cjs`, `.github/workflows/deploy.yml`) e como o navegador percebe uma versão nova (`src/lib/version-check.ts`).
> Fontes lidas por inteiro: `scripts/build.mjs` (95 linhas), `server.js` (252), `boot.cjs` (7), `.github/workflows/deploy.yml` (75), `DEPLOY_HOSTINGER.md`, `docs/reports/2026-08-18-deploy-outage-esbuild-envvars.md`, `src/lib/version-check.ts` (166), `src/lib/env.ts` (54), `vite.config.ts`. Conferidos: `package.json` (scripts e `engines`), `.gitignore`.
> Fora do escopo (outras units): as regras de negócio do app, as variáveis de integração em si (cada unit descreve as suas) e o painel da Hostinger (**sistema externo, fora do repositório**).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

O app é compilado pelo Vite (TanStack Start) em `dist/client` (arquivos estáticos) e `dist/server/index.js` (SSR). Em produção, um servidor Node mínimo (`server.js`) serve os estáticos e repassa o resto ao SSR; o Passenger/LiteSpeed da Hostinger o carrega, com `boot.cjs` como entrada alternativa. **A cada push em `main` acontecem dois deploys independentes:** o workflow do GitHub (valida por SSH em `nodejs/`) e o painel "Node.js App" da Hostinger (publica em `hbuilds/versions/<uuid>/`, e é **esse** que o Passenger serve). O build é protegido contra falta de threads da hospedagem compartilhada e restaura o `dist/` anterior se falhar. Cada build grava o horário num arquivo `version.json` para o navegador avisar sobre atualização. 🟢

## Responsabilidades

- Compilar o app com limites de memória e threads compatíveis com a hospedagem compartilhada. 🟢
- Preservar o `dist/` anterior quando o build falha. 🟢
- Servir arquivos estáticos e encaminhar as demais rotas ao SSR. 🟢
- Carregar variáveis de ambiente (arquivo da Hostinger no build; `.env.local` e `.env` em execução). 🟢
- Validar o deploy por SSH (atualizar código, instalar, buildar, testar `require`, reiniciar, conferir `/login`). 🟢
- Marcar a versão publicada e avisar abas abertas sobre atualização. 🟢

## Regras de Negócio

### Build (`scripts/build.mjs`)

- **RN-01** — Se existir o arquivo `.env` da Hostinger em `/home/u969661049/domains/vprequisicoes.vpsistema.com/public_html/.builds/config/.env` (**caminho fixo no código**), as variáveis dele são carregadas no ambiente do build, **sobrescrevendo** as já existentes; aspas das pontas são removidas; linhas fora do padrão `NOME=valor` são ignoradas. 🟢 (`build.mjs:12-23`)
- **RN-02** — O build grava `src/lib/build-info.generated.ts` com `BUILD_TIME` (ISO) **antes** de compilar; o arquivo é **versionado no git**, então cada build deixa a árvore de trabalho modificada. 🟢 (`:29-42`; `git ls-files`)
- **RN-03** — O commit atual é lido de `git rev-parse HEAD`; sem `.git`, vale `"unknown"`. 🟢 (`:30-35`)
- **RN-04** — **Backup do `dist/`:** o `dist/` anterior é renomeado para `dist.bak` antes do build (apagando um `dist.bak` velho); se o build falhar, o `dist/` parcial é removido e o backup restaurado; se der certo, o backup é apagado. Motivo: o Vite limpa `dist/` ao começar e uma falha deixava o site sem `dist/server/index.js`. 🟢 (`:44-84`)
- **RN-05** — O `vite build` roda com `NODE_OPTIONS=--max-old-space-size=2048`, `GOMAXPROCS=2` (binários Go do esbuild) e `RAYON_NUM_THREADS=2` (binários Rust: lightningcss/oxc), por causa do limite de processos/threads (`ulimit -u`) da conta compartilhada. 🟢 (`:56-75`)
- **RN-06** — Se o build termina com sucesso, grava `dist/client/version.json` com `{buildTime, commit}`; se `dist/client` não existir, só avisa e **segue com sucesso** (sem `version.json`). 🟢 (`:86-94`)
- **RN-07** — Falha do build: restaura o backup e **sai com o código do `vite`** (ou 1). 🟢 (`:77-82`)
- **RN-08** — Mesmo script usado no Windows (`shell` ligado em `win32`); Node mínimo `>=22.12.0` em `engines`. 🟢 (`:56-58`; `package.json`)

### Servidor (`server.js`)

- **RN-09** — Erros não capturados e promessas rejeitadas **derrubam o processo** (`exit 1`) depois de logar; o Passenger o sobe de novo. 🟢 (`server.js:10-17`)
- **RN-10** — Porta `PORT` (padrão 3000) e `HOST` (padrão `0.0.0.0`). 🟢 (`:22-23`)
- **RN-11** — Carrega `.env.local` e depois `.env` **do diretório de trabalho** (`process.cwd()`), sem sobrescrever variável já definida; aceita comentários e aspas. 🟢 (`:51-93`)
- **RN-12** — O SSR é carregado por `import()` **sem `await` no topo do módulo**, porque o Passenger usa `require()` e falha com `ERR_REQUIRE_ASYNC_MODULE`; falha ao carregar derruba o processo. 🟢 (`:95-107`)
- **RN-13** — **Arquivos estáticos primeiro:** se o caminho existe em `dist/client` e é arquivo, é servido com `Cache-Control` de 1 ano e `immutable` para `/assets/` e **300 s** para o resto; `HEAD` não envia corpo. Senão, a requisição vai ao SSR. 🟢 (`:191-222`)
- **RN-14** — Proteção de caminho: `normalize`, remoção de `../` e conferência de que o caminho final **começa com** `dist/client`. A conferência é por prefixo de texto, sem separador. 🟢 (`:177-189`) 🟡 alcance
- **RN-15** — Origem da requisição: `APP_ORIGIN` se válido; senão, **o cabeçalho `Host` da própria requisição** (com `https://`); senão `http://localhost:<porta>`. 🟢 (`:119-137`)
- **RN-16** — O corpo de `POST`/`PUT` etc. é repassado como fluxo, **sem limite de tamanho** na camada Node. 🟢 (`:158-161`)
- **RN-17** — **Erro no processamento devolve 500 com a pilha de erro no corpo** (`[DEBUG] Erro:` + `stack`). 🟢 (`:234-241`)
- **RN-18** — **Sem compressão, sem cabeçalhos de segurança** (CSP, HSTS, `X-Frame-Options`…), sem rota de saúde e sem limite de taxa em `server.js`. 🟢 (ausência) 🟡 podem existir no Passenger/`.htaccess`
- **RN-19** — Tipos MIME fixos para 15 extensões; demais `application/octet-stream`. 🟢 (`:29-49`)
- **RN-20** — `boot.cjs` é um envoltório CommonJS que faz `import("./server.js")`; serve de entrada alternativa se o `require` direto falhar. 🟢 (`boot.cjs`)

### Workflow de deploy (`.github/workflows/deploy.yml`)

- **RN-21** — Dispara em **push na `main`** e manualmente (`workflow_dispatch`); conecta por **SSH com usuário e senha** (segredos `HOSTINGER_SSH_HOST/USER/PASS`), porta fixa 65002, tempo máximo 15 min, ação `appleboy/ssh-action@v1.0.3`. 🟢 (`:3-19`)
- **RN-22** — No servidor (`~/domains/vprequisicoes.vpsistema.com/nodejs`, Node 22 `alt-nodejs22`): `git fetch` + `git reset --hard origin/main`; cria o link simbólico `.env` → arquivo da Hostinger; `npm ci` (com queda para `npm install`); `npm run build`. 🟢 (`:21-33`)
- **RN-23** — **Build falho não derruba o app:** a falha é guardada (`BUILD_FAILED`), o `dist/` anterior fica no ar, o script segue e **o job termina com `exit 1`** ao final. 🟢 (`:32-36`, `:71-74`)
- **RN-24** — **Teste de carga:** roda `require('./server.js')` em `PORT=3199` por 3 s; se falhar, **altera `PassengerStartupFile` para `boot.cjs`** no `.htaccess` do domínio (arquivo fora do repositório). 🟢 (`:37-46`)
- **RN-25** — Diagnóstico impresso no log: destino de `hbuilds/current`, datas do `dist/server/index.js` nos dois diretórios, final do `console.log` do app real, logs recentes e **nomes** (sem valores) das variáveis dos dois `.env`. 🟢 (`:47-62`)
- **RN-26** — Reinicia o app com `tmp/restart.txt` (Passenger), espera 5 s, testa `GET /login` no domínio (corpo e código) e mostra o final de `console.log`. O resultado do `curl` **não decide** o sucesso do job. 🟢 (`:63-70`)
- **RN-27** — **Dois deploys concorrentes:** o painel da Hostinger faz seu próprio build (webhook do GitHub) em `hbuilds/versions/<uuid>/` e troca `hbuilds/current`; é ele que o Passenger serve (`PassengerAppRoot`). O workflow é só **validação** e compete pelos mesmos limites de threads. Workflow "verde" não garante que o painel publicou. 🟢 (`DEPLOY_HOSTINGER.md:7-28`; relatório)
- **RN-28** — O `.env` simbólico do workflow aponta para um arquivo que **pode não existir mais**; o app real usa as variáveis do painel, não um arquivo. 🟢 (relatório, causa raiz 2)

### Variáveis de ambiente e aviso de versão

- **RN-29** — **Críticas, sem padrão no código:** `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; ausência lança erro e **toda página que usa o Supabase no SSR responde 500** (causa do incidente de 18/08/2026). A leitura só ocorre quando a função é chamada, **não na subida**. 🟢 (`env.ts:17-36`; relatório)
- **RN-30** — `OMIE_APP_KEY` e `OMIE_APP_SECRET` também sem padrão; falta vira erro só quando uma chamada ao Omie acontece. As demais (`VPCLICK_*`, `EVOLUTION_*`, `DEFAULT_REQUESTER_*`, `APP_ORIGIN`, `VITE_TRACK_ACTIVITY_KEY`) têm padrão ou são opcionais. 🟢 (`env.ts:40-53`; `DEPLOY_HOSTINGER.md:85-93`)
- **RN-31** — Em `env.ts`, valor lido no navegador vem de `import.meta.env` e, no servidor, de `process.env`; **variáveis `VITE_*` são embutidas no bundle em tempo de build**. 🟢 (`env.ts:1-14`; `vite.config.ts`) 🟡 detalhe da injeção
- **RN-32** — **Aviso de atualização:** a cada 5 min, ao voltar à aba e ao reconectar, o navegador lê `/version.json?t=<agora>` (sem cache) e, se o `buildTime` for diferente do embutido no bundle, mostra um aviso fixo com o botão "Atualizar agora"; o primeiro teste ocorre após 15 s. Não força o recarregamento. 🟢 (`version-check.ts:12-13`, `:109-139`)
- **RN-33** — O aviso é **dado uma vez por versão** (marca no `localStorage`, compartilhada entre abas); "Atualizar agora" limpa o cache **desta origem** (Cache Storage, service workers, rebusca da página e de `/`), **sem tocar** em cookies, `localStorage` ou `sessionStorage` (login SSO vem do `vpsistema.com`), e recarrega; se demorar mais de 8 s, recarrega mesmo assim. 🟢 (`:68-101`, `:125-135`)
- **RN-34** — Em desenvolvimento (`BUILD_TIME === "dev"`) a verificação fica desligada; o rodapé do menu lateral mostra "Última atualização" com a data do build da aba. 🟢 (`version-check.ts:50-57`, `:111`; `app-sidebar.tsx`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Compilar o app para produção | Must | `npm run build` gera `dist/client` e `dist/server/index.js` |
| RF-02 | Nunca deixar o site sem artefato por falha de build | Must | Build falho restaura o `dist/` anterior |
| RF-03 | Servir estáticos e SSR a partir de um único processo Node | Must | `/assets/…` servido do disco; demais rotas pelo SSR |
| RF-04 | Funcionar sob o Passenger da Hostinger | Must | `require('./server.js')` sobe sem erro; `boot.cjs` como alternativa |
| RF-05 | Validar o deploy e reiniciar o app | Should | Workflow atualiza, builda, testa e reinicia |
| RF-06 | Sinalizar build falho como job falho | Should | Falha de build termina o job com erro |
| RF-07 | Registrar versão (horário e commit) no build | Should | `version.json` gravado em `dist/client` |
| RF-08 | Avisar usuários de abas abertas sobre nova versão | Should | Aviso aparece em até 5 min, uma vez por versão |
| RF-09 | Carregar variáveis de ambiente de arquivos e do painel | Must | Build e servidor enxergam as variáveis críticas |
| RF-10 | Expor diagnóstico do deploy no log | Could | Log mostra destino de `hbuilds/current` e nomes de variáveis |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Disponibilidade | Restauração automática do `dist/` e job falho em vez de silencioso | `build.mjs:44-84`; `deploy.yml:32-36` | 🟢 |
| Disponibilidade | Build limitado a 2 threads e 2 GB de memória | `build.mjs:56-75` | 🟢 |
| Disponibilidade | Dois deploys concorrentes disputam os mesmos limites | `DEPLOY_HOSTINGER.md:7-28` | 🟢 |
| Segurança | Pilha de erro exposta ao cliente em 500 | `server.js:234-241` | 🟢 |
| Segurança | Origem derivada do cabeçalho `Host` quando `APP_ORIGIN` falta | `server.js:119-137` | 🟢 |
| Segurança | Acesso SSH por senha (não por chave) em segredo do GitHub | `deploy.yml:15-17` | 🟢 |
| Segurança | Sem cabeçalhos de segurança nem compressão no servidor Node | `server.js` (ausência) | 🟡 |
| Desempenho | Estáticos com cache longo e `immutable` para `/assets/` | `server.js:209-213` | 🟢 |
| Desempenho | Sem compressão HTTP no servidor Node | `server.js` (ausência) | 🟡 |
| Operabilidade | Caminhos e usuário da Hostinger fixos no código | `build.mjs:12-13`; `deploy.yml:21-28` | 🟢 |
| Operabilidade | Variáveis críticas só falham na primeira chamada, não na subida | `env.ts:17-36` | 🟢 |
| Reprodutibilidade | Arquivo gerado e versionado é reescrito a cada build | `build.mjs:37-42` | 🟢 |
| Testabilidade | Nenhum teste do build, do servidor ou do workflow. `src/lib/__tests__/version-check.test.ts` cobre `clearSiteCacheAndReload` (3 casos: limpa cache, preserva login SSO, recarrega mesmo com falha); `startVersionCheck` e `formatBuildTimeShort` não têm teste | `version-check.test.ts:35-68` | 🟢 |

> Inferido a partir do código. Validar com quem administra a Hostinger.

## Critérios de Aceitação

```gherkin
Dado um build que falha por falta de threads
Quando scripts/build.mjs termina com erro do vite
Então o dist/ parcial é removido e o dist/ anterior é restaurado
  E o processo sai com o código do vite

Dado um build bem-sucedido
Quando o script termina
Então dist/client/version.json contém buildTime e commit

Dado um arquivo existente em dist/client/assets
Quando o navegador o pede
Então o servidor o devolve com cache de 1 ano e imutável

Dado uma rota sem arquivo estático
Quando a requisição chega
Então o handler SSR a atende

Dado um erro não tratado ao processar uma requisição
Quando o servidor responde
Então devolve 500 com a pilha no corpo   # comportamento atual, ver lacuna 3

Dado as variáveis do Supabase ausentes no painel
Quando qualquer página que usa o Supabase é pedida no SSR
Então a resposta é 500 "HTTPError"   # incidente de 18/08/2026

Dado um push na main
Quando o workflow roda e o build falha
Então o app continua servindo o dist/ anterior e o job termina com erro

Dado uma aba aberta com versão antiga
Quando o version.json traz outro buildTime
Então aparece o aviso "Este site foi atualizado…" uma única vez por versão
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Restaurar `dist/` em falha de build | Must | O incidente de 18/08/2026 mostrou o custo |
| Servir estáticos e SSR; compatível com o Passenger | Must | Sem isso o site não existe |
| Variáveis críticas disponíveis | Must | Sem elas todo SSR com Supabase falha |
| Job falho em build falho | Should | Evita sucesso aparente |
| Aviso de versão | Should | Evita abas presas ao bundle antigo |
| Diagnóstico no log | Could | Apoio operacional |

> Prioridade inferida pelo incidente documentado e pelo desenho.

## Lacunas e Riscos

1. 🔴 **Erro 500 com pilha no corpo** (`[DEBUG] Erro:` + `stack`): expõe caminhos e detalhes internos a qualquer visitante.
2. 🔴 **Dois deploys concorrentes** e workflow "verde" sem garantir a publicação; não há verificação de que `hbuilds/current` avançou para o commit esperado.
3. 🔴 **Credenciais de SSH por senha** em segredo do GitHub, com comandos de `reset --hard` e escrita no `.htaccess` do domínio; acesso amplo ao servidor de produção.
4. 🟡 **Origem pelo cabeçalho `Host`** quando `APP_ORIGIN` falta (links e redirecionamentos podem refletir um `Host` forjado).
5. 🟡 **Sem cabeçalhos de segurança, compressão, limite de corpo nem rota de saúde** em `server.js`; podem existir no Passenger/`.htaccess` (fora do repositório).
6. 🟡 **Variáveis críticas só falham na primeira chamada**, não na subida; site "sobe" e responde 500 em todas as páginas (incidente de 18/08/2026). Nenhuma checagem na inicialização nem no workflow.
7. 🟡 **Caminho e usuário da Hostinger fixos** em `build.mjs` e `deploy.yml`; `.env` simbólico pode apontar para arquivo inexistente.
8. 🟡 **`build-info.generated.ts` versionado e reescrito a cada build:** gera diferenças locais e risco de commit acidental; o `git reset --hard` do workflow o reverte.
9. 🟡 **Proteção de caminho por prefixo de texto** (`startsWith` sem separador) e `version.json` com cache de 300 s no servidor (o cliente contorna com `no-store` e `?t=`).
10. 🟡 **Teste de `require` só valida 3 s** e depois **edita o `.htaccess`** em caso de falha, sem backup do arquivo.
11. 🟡 **Sem testes** do build, do servidor e do workflow. (Correção feita na matriz de rastreabilidade: `version-check.test.ts` existe e cobre só `clearSiteCacheAndReload`; `startVersionCheck` e `formatBuildTimeShort` continuam sem teste.)
12. 🔴 **Cobertura:** o painel da Hostinger, o `.htaccess`, `PassengerAppRoot`, o plugin de build (`@lovable.dev/vite-tanstack-config`, com Cloudflare só no build) e as variáveis reais em produção não estão no repositório; a unit é `partial`.

## Rastreabilidade de Código

| Arquivo | Função / Objeto | Cobertura |
|---------|-----------------|-----------|
| `scripts/build.mjs` | carga do `.env` da Hostinger, `build-info`, backup/restauração de `dist/`, limites de threads e memória, `version.json` | 🟢 |
| `server.js` | `loadEnvFile`, `tryServeStatic`, `resolveStaticPath`, `toWebRequest`, `sendWebResponse`, tratamento de erro 500 | 🟢 |
| `boot.cjs` | entrada CommonJS alternativa | 🟢 |
| `.github/workflows/deploy.yml` | job `deploy` (SSH, build, teste de `require`, reinício, diagnóstico) | 🟢 |
| `src/lib/version-check.ts` | `startVersionCheck`, `clearSiteCacheAndReload`, `formatBuildTimeShort` | 🟢 |
| `src/lib/build-info.generated.ts` | `BUILD_TIME` (gerado) | 🟢 |
| `src/lib/env.ts` | `requireEnv`, `getSupabaseEnv`, `getOmieEnv`, `getDefaultRequester` | 🟢 |
| `DEPLOY_HOSTINGER.md`, `docs/reports/2026-08-18-deploy-outage-esbuild-envvars.md` | procedimento e incidente | 🟢 |
| `vite.config.ts` | configuração herdada de `@lovable.dev/vite-tanstack-config` | 🟡 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P2 — Corrigir.** O 500 deve devolver mensagem genérica; a pilha fica só no log. A tarefa **T-20** passa de 'depende de decisão' a **decidida**.
- **P13 — Intencional.** Os **dois deploys concorrentes** e o **SSH por senha** foram aceitos (decisão confirmada); as tarefas T-21 e T-23/T-24 ficam como **melhoria opcional**.
