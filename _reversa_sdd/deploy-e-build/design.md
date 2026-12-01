# deploy-e-build, Design Técnico

> Spec `design.md` da unit **Deploy e build**: o COMO.
> Fontes lidas por inteiro: `scripts/build.mjs`, `server.js`, `boot.cjs`, `.github/workflows/deploy.yml`, `src/lib/version-check.ts`, `src/lib/env.ts`, `DEPLOY_HOSTINGER.md`, `docs/reports/2026-08-18-deploy-outage-esbuild-envvars.md`. Regras `RN-xx` e lacunas numeradas vêm de `requirements.md` desta pasta.
> Fora do repositório (sistema externo): painel "Node.js App" da Hostinger, `.htaccess` do domínio, `PassengerAppRoot`, variáveis reais de produção.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

Não há API de negócio. A interface é de linha de comando, de processo HTTP e de arquivos.

### Comandos e pontos de entrada 🟢

| Entrada | Quem executa | Efeito |
|---------|--------------|--------|
| `npm run build` | desenvolvedor, workflow, painel da Hostinger | roda `scripts/build.mjs` → `vite build` |
| `npm run start` | Passenger / manual | `node server.js` |
| `require('./server.js')` | Passenger (LiteSpeed) | sobe o servidor HTTP |
| `boot.cjs` | Passenger, se `PassengerStartupFile` apontar para ele | `import("./server.js")` (RN-20) |
| workflow `deploy` | push em `main` ou `workflow_dispatch` | validação por SSH (RN-21) |

### Variáveis de ambiente por fase 🟢

| Variável | Fase | Padrão | Falta vira |
|----------|------|--------|-----------|
| `PORT` | servidor | `3000` | usa o padrão |
| `HOST` | servidor | `0.0.0.0` | usa o padrão |
| `APP_ORIGIN` | servidor | ausente | usa o cabeçalho `Host` (RN-15) |
| `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` | build (embutidas no bundle) e SSR | nenhum | erro na 1ª chamada (RN-29) |
| `SUPABASE_SERVICE_ROLE_KEY` | SSR | nenhum | erro na 1ª chamada (RN-29) |
| `OMIE_APP_KEY`, `OMIE_APP_SECRET` | SSR | nenhum | erro só ao chamar o Omie (RN-30) |
| `NODE_OPTIONS`, `GOMAXPROCS`, `RAYON_NUM_THREADS` | build, definidas pelo `build.mjs` | 2048 MB / 2 / 2 | n/a (RN-05) |
| `HOSTINGER_SSH_HOST/USER/PASS` | workflow (segredos do GitHub) | nenhum | workflow falha ao conectar |

### Arquivos produzidos 🟢

| Arquivo | Gerado por | Conteúdo |
|---------|-----------|----------|
| `src/lib/build-info.generated.ts` | `build.mjs` (antes do `vite build`) | `BUILD_TIME`, commit; **versionado no git** (RN-02) |
| `dist/client/**` | `vite build` | estáticos servidos pelo `server.js` |
| `dist/server/index.js` | `vite build` | handler SSR com `default.fetch(Request)` |
| `dist/client/version.json` | `build.mjs` (depois do build) | `{buildTime, commit}` (RN-06) |
| `dist.bak/` | `build.mjs` | cópia temporária do `dist/` anterior (RN-04) |

### Funções de `server.js` 🟢

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `loadEnvFile` | `(path)` | `void` | lê `.env.local` e `.env` de `process.cwd()`; não sobrescreve variável já definida (RN-11) |
| `toNodeHeaders` | `(Headers)` | objeto simples | converte cabeçalhos web para Node |
| `toWebRequest` | `(req)` | `Request` | calcula a origem (RN-15); corpo de `POST` etc. vira fluxo sem limite (RN-16) |
| `sendWebResponse` | `(res, Response)` | `Promise<void>` | grava status e cabeçalhos e liga o corpo ao `res` por `pipe` |
| `resolveStaticPath` | `(pathname)` | caminho absoluto ou `null` | normaliza, tira `../`, confere prefixo `dist/client` (RN-14) |
| `tryServeStatic` | `(req, res)` | `Promise<boolean>` | `true` se serviu um arquivo (RN-13) |
| `getMimeType` | `(path)` | string | 15 extensões fixas, resto `application/octet-stream` (RN-19) |

### Funções de `src/lib/version-check.ts` 🟢

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `startVersionCheck` | `()` | função de limpeza | registra timer de 15 s, intervalo de 5 min, `visibilitychange` e `online` (RN-32) |
| `clearSiteCacheAndReload` | `(win = window)` | `Promise<void>` | limpa Cache Storage e service workers da origem, rebusca a página e `/`, recarrega (RN-33) |
| `formatBuildTimeShort` | `(buildTime)` | `string \| null` | `null` para `"dev"` ou data inválida; usado pelo rodapé do menu lateral (RN-34) |

## Fluxo Principal

### A. Build (`scripts/build.mjs`)
1. Se existir o `.env` da Hostinger (caminho fixo), carrega as variáveis, sobrescrevendo as do ambiente (RN-01). 🟢
2. Lê o commit com `git rev-parse HEAD`; sem `.git`, usa `"unknown"` (RN-03). 🟢
3. Grava `src/lib/build-info.generated.ts` com o horário ISO (RN-02). 🟢
4. Renomeia `dist/` para `dist.bak/`, apagando um `dist.bak/` anterior (RN-04). 🟢
5. Executa `vite build` com `NODE_OPTIONS=--max-old-space-size=2048`, `GOMAXPROCS=2` e `RAYON_NUM_THREADS=2` (RN-05). 🟢
6. Se deu certo: grava `dist/client/version.json` e apaga `dist.bak/` (RN-06). 🟢

### B. Atendimento de uma requisição (`server.js`)
1. Na subida, carrega `.env.local` e `.env`, define porta e host (RN-10, RN-11). 🟢
2. Dispara `import(dist/server/index.js)` **sem `await` no topo**, guardando a promessa `appPromise` (RN-12). 🟢
3. Para cada requisição, `tryServeStatic` resolve o caminho em `dist/client`. Se for arquivo, responde 200 com `cache-control` de 1 ano e `immutable` em `/assets/`, ou 300 s no resto (RN-13). 🟢
4. Senão, `toWebRequest` monta o `Request`, aguarda `appPromise` e chama `app.fetch(request)`. 🟢
5. `sendWebResponse` devolve status, cabeçalhos e corpo. 🟢

### C. Deploy pelo workflow (`.github/workflows/deploy.yml`)
1. Em push na `main`, conecta por SSH (porta 65002, limite de 15 min) (RN-21). 🟢
2. `git fetch` + `git reset --hard origin/main`, link simbólico `.env`, `npm ci` (com queda para `npm install`) e `npm run build` (RN-22). 🟢
3. Falha de build vira `BUILD_FAILED`; o script segue (RN-23). 🟢
4. Teste de carga: `require('./server.js')` com `PORT=3199` por 3 s; se falhar, troca `PassengerStartupFile` para `boot.cjs` no `.htaccess` (RN-24). 🟢
5. Imprime o diagnóstico (destino de `hbuilds/current`, datas, nomes das variáveis) (RN-25). 🟢
6. Reinicia com `tmp/restart.txt`, espera 5 s, testa `GET /login`, mostra o final do log (RN-26). 🟢
7. Se `BUILD_FAILED`, termina com `exit 1` (RN-23). 🟢

### D. Aviso de nova versão (navegador)
1. `startVersionCheck` agenda a 1ª checagem para 15 s depois, e depois a cada 5 min, ao voltar à aba e ao reconectar. 🟢
2. `check` ignora a execução se já avisou ou se `BUILD_TIME === "dev"`. 🟢
3. Lê `/version.json?t=<agora>` com `cache: "no-store"`. Se `buildTime` for diferente do embutido, confere a marca `vp_version_notified_build` no `localStorage`. 🟢
4. Sem marca, grava a marca e mostra o aviso com duração infinita e o botão "Atualizar agora" (RN-33). 🟢
5. O botão mostra "Limpando o cache…", arma um recarregamento de segurança em 8 s e chama `clearSiteCacheAndReload`. 🟢

## Fluxos Alternativos

- **Build falha:** remove o `dist/` parcial, restaura `dist.bak/` e sai com o código do `vite` ou 1 (RN-07). 🟢
- **Sem `dist/client` após o build:** avisa e termina com sucesso, sem `version.json` (RN-06). 🟢
- **Falha ao carregar `dist/server/index.js`:** loga e encerra com `exit 1`; o Passenger sobe de novo (RN-12). 🟢
- **Erro não capturado ou promessa rejeitada:** loga e encerra com `exit 1` (RN-09). 🟢
- **Erro em requisição:** responde 500 com `[DEBUG] Erro:` e a pilha no corpo (RN-17). 🟢 (🔴 lacuna 1)
- **`APP_ORIGIN` inválido:** cai para `http://localhost:<porta>`; ausente: usa o cabeçalho `Host` (RN-15). 🟢
- **Caminho fora de `dist/client`:** `resolveStaticPath` devolve `null` e a requisição vai ao SSR. 🟢
- **Teste de `require` falha no workflow:** altera o `.htaccess` para `boot.cjs`, sem backup do arquivo (RN-24). 🟢
- **`localStorage` indisponível:** o aviso pode repetir em cada checagem desta aba, mas a checagem continua. 🟢
- **Cache Storage ou service worker indisponível:** o `try/catch` ignora e segue para a rebusca e o recarregamento. 🟢
- **Rede offline na checagem:** engole o erro e tenta no próximo ciclo. 🟢

## Dependências

- **Vite e TanStack Start** (via `@lovable.dev/vite-tanstack-config`): geram `dist/client` e `dist/server`. 🟡 detalhe da configuração herdada, fora do repositório.
- **Passenger / LiteSpeed da Hostinger:** carrega `server.js` por `require()` e reinicia por `tmp/restart.txt`. 🟢
- **Painel "Node.js App" da Hostinger:** segundo deploy, independente, que publica em `hbuilds/versions/<uuid>/` e troca `hbuilds/current` (RN-27). 🟢
- **GitHub Actions e `appleboy/ssh-action@v1.0.3`:** executam o workflow. 🟢
- **Git:** fornece o commit para o `build-info` e `version.json`. 🟢
- **Node `>=22.12.0`** (`engines`); no servidor, `alt-nodejs22`. 🟢
- **`sonner`:** exibe o aviso de nova versão. 🟢
- **`src/lib/env.ts`:** `requireEnv`, `getSupabaseEnv`, `getOmieEnv`, `getDefaultRequester`; lê `import.meta.env` no navegador e `process.env` no servidor (RN-31). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Backup e restauração de `dist/` em torno do build | `build.mjs:44-84`; relatório de 18/08/2026 | 🟢 |
| Limitar threads (`GOMAXPROCS`, `RAYON_NUM_THREADS`) e memória do build | `build.mjs:56-75` | 🟢 |
| Um único processo Node serve estáticos e SSR | `server.js:191-233` | 🟢 |
| Importação do SSR sem `await` no topo, por causa do `require()` do Passenger | `server.js:95-99` | 🟢 |
| Estáticos antes do SSR, com cache imutável só para `/assets/` (nomes com hash) | `server.js:209-213` | 🟢 |
| `process.exit(1)` em erro fatal, deixando o Passenger reiniciar | `server.js:10-17`, `:104-106` | 🟢 |
| `boot.cjs` como entrada de reserva, acionada pelo teste de `require` do workflow | `boot.cjs`; `deploy.yml:37-46` | 🟢 |
| Workflow como validação e não como publicação | `DEPLOY_HOSTINGER.md:7-28` | 🟢 |
| Falha de build sinalizada no fim do job, sem derrubar o `dist/` em uso | `deploy.yml:32-36`, `:71-74` | 🟢 |
| `version.json` com `no-store` e `?t=` no cliente para furar o cache de 300 s do servidor | `version-check.ts:119`; `server.js:210` | 🟢 |
| Aviso de versão uma vez por versão, compartilhado entre abas por `localStorage` | `version-check.ts:20-37` | 🟢 |
| "Atualizar agora" limpa só a origem atual, sem tocar em cookies ou storage (login SSO vem do `vpsistema.com`) | `version-check.ts:64-111` | 🟢 |
| Variáveis críticas lidas sob demanda e não na subida | `env.ts:17-36` | 🟢 |
| Pilha de erro devolvida no corpo do 500 (depuração) | `server.js:236-240` | 🟢 intenção 🟡 |

## Estado Interno

- **`server.js`:** `appPromise` (handler SSR carregado uma vez), `port`, `host`, `clientDir`; sem estado por requisição. 🟢
- **`build.mjs`:** estado só durante a execução (`dist.bak`, código de saída). 🟢
- **Navegador:** variável `notified` (memória da aba), marca `vp_version_notified_build` no `localStorage`, `BUILD_TIME` embutido no bundle. 🟢
- **Servidor da Hostinger (fora do repositório):** `hbuilds/current`, `hbuilds/versions/<uuid>/`, `.htaccess`, `tmp/restart.txt`. 🟡

## Observabilidade

- **Servidor:** `console.log` de `[server] Carregando…`, `carregado com sucesso`, `rodando em http://host:porta`; `console.error` em falha de carga, erro de requisição e erro de subida (`server.js:95-107`, `:235`, `:245`, `:250`). 🟢
- **Workflow:** diagnóstico no log do job (destino de `hbuilds/current`, datas dos `dist/server/index.js`, final de `console.log`, nomes das variáveis dos dois `.env`, resposta de `GET /login`) (RN-25, RN-26). 🟢
- **Build:** avisos no terminal; `version.json` e `BUILD_TIME` identificam a versão publicada; o rodapé do menu lateral mostra "Última atualização". 🟢
- **Sem** rota de saúde, métricas ou rastreamento de erro no `server.js`. 🟡

## Riscos e Lacunas

- 🔴 **Pilha de erro no corpo do 500** expõe caminhos e detalhes internos a qualquer visitante (lacuna 1).
- 🔴 **Dois deploys concorrentes:** nada confere que `hbuilds/current` avançou para o commit esperado; workflow verde não prova publicação (lacuna 2).
- 🔴 **SSH por senha** com `reset --hard` e escrita no `.htaccess` de produção (lacuna 3).
- 🔴 **Sistema externo fora do repositório** (painel, `.htaccess`, `PassengerAppRoot`, plugin de build, variáveis reais): a unit é `partial` (lacuna 12).
- 🟡 **Origem pelo cabeçalho `Host`** quando `APP_ORIGIN` falta (lacuna 4).
- 🟡 **`server.js` sem cabeçalhos de segurança, compressão, limite de corpo ou rota de saúde**; podem estar no Passenger (lacuna 5).
- 🟡 **Variáveis críticas só falham na 1ª chamada:** o site sobe e responde 500 nas páginas com Supabase; nenhuma checagem na subida ou no workflow (lacuna 6).
- 🟡 **Caminho e usuário da Hostinger fixos**; o `.env` simbólico pode apontar para arquivo inexistente (lacuna 7).
- 🟡 **`build-info.generated.ts` versionado e reescrito a cada build** (lacuna 8).
- 🟡 **`resolveStaticPath` confere prefixo de texto** (`startsWith` sem separador): um diretório irmão cujo nome comece com `client` (ex.: `dist/client-x`) passaria na conferência; na prática o caminho sai de `join(clientDir, …)` e `..` é removido, então o alcance parece pequeno (lacuna 9).
- 🟡 **Teste de `require` de apenas 3 s**, seguido de edição do `.htaccess` sem backup (lacuna 10).
- 🟡 **Sem testes** de build, servidor e workflow (lacuna 11). Só `clearSiteCacheAndReload` tem teste (`src/lib/__tests__/version-check.test.ts`, 3 casos).
- 🟡 **Hipótese não conferida:** o aviso de versão depende de `server.js` servir `version.json` na raiz de `dist/client`; isso decorre do código, mas não foi confirmado em produção.
