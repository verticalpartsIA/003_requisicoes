# deploy-e-build, Tarefas de Implementação

> Sequência executável para reimplementar a unit **Deploy e build** (build, servidor Node, workflow de deploy e aviso de nova versão) a partir do legado.
> Referências: `requirements.md` (RN/RF e lacunas) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Node `>=22.12.0` (`engines`); no servidor, `alt-nodejs22`. 🟢
- [ ] Projeto Vite com TanStack Start gerando `dist/client` e `dist/server/index.js` (handler com `default.fetch(Request)`). 🟢
- [ ] Hospedagem compartilhada da Hostinger com Passenger/LiteSpeed e o painel "Node.js App" ligado ao GitHub (**fora do repositório**). 🟢
- [ ] Segredos do GitHub `HOSTINGER_SSH_HOST`, `HOSTINGER_SSH_USER`, `HOSTINGER_SSH_PASS`; SSH na porta 65002. 🟢
- [ ] Variáveis de produção cadastradas no painel: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `OMIE_APP_KEY`, `OMIE_APP_SECRET` e as opcionais (`APP_ORIGIN`, `VPCLICK_*`, `EVOLUTION_*`, `DEFAULT_REQUESTER_*`, `VITE_TRACK_ACTIVITY_KEY`). 🟢
- [ ] Lista real das variáveis, `PassengerAppRoot`, `.htaccess` e caminho do `.env` da Hostinger confirmados com quem administra a conta. 🔴
- [ ] `src/lib/build-info.generated.ts` presente no repositório (exporta `BUILD_TIME`) para o código do navegador compilar. 🟢

## Tarefas

### Build

- [ ] T-01, `scripts/build.mjs`: carregar o `.env` da Hostinger (caminho fixo) sobrescrevendo o ambiente, removendo aspas das pontas e ignorando linhas fora de `NOME=valor`.
  - Origem no legado: `scripts/build.mjs:12-23`
  - Critério de pronto: variável do arquivo prevalece sobre a do ambiente; linha inválida é ignorada; arquivo ausente não gera erro.
  - Confiança: 🟢

- [ ] T-02, Gravar `src/lib/build-info.generated.ts` com `BUILD_TIME` (ISO) antes de compilar, lendo o commit por `git rev-parse HEAD` (`"unknown"` sem `.git`).
  - Origem: `build.mjs:29-42`
  - Critério de pronto: após o build, o arquivo traz o horário novo; fora de um repositório git o commit é `unknown`.
  - Confiança: 🟢

- [ ] T-03, Backup e restauração do `dist/`: renomear para `dist.bak` (apagando um `dist.bak` velho) antes do build; em falha, remover o `dist/` parcial e restaurar; em sucesso, apagar o backup.
  - Origem: `build.mjs:44-84`
  - Critério de pronto: forçar falha do `vite` deixa o `dist/` anterior intacto e o processo sai com o código do `vite`; sucesso não deixa `dist.bak`.
  - Confiança: 🟢

- [ ] T-04, Executar `vite build` com `NODE_OPTIONS=--max-old-space-size=2048`, `GOMAXPROCS=2` e `RAYON_NUM_THREADS=2`; usar `shell` em `win32`.
  - Origem: `build.mjs:56-75`
  - Critério de pronto: o build conclui na hospedagem compartilhada sem estourar processos; roda igual no Windows.
  - Confiança: 🟢

- [ ] T-05, Gravar `dist/client/version.json` com `{buildTime, commit}` após o sucesso; se `dist/client` não existir, só avisar e seguir.
  - Origem: `build.mjs:86-94`
  - Critério de pronto: `version.json` existe após o build e o `buildTime` bate com o de `build-info.generated.ts`.
  - Confiança: 🟢

### Servidor

- [ ] T-06, `server.js`: encerrar o processo (`exit 1`) depois de registrar `uncaughtException` e `unhandledRejection`; porta `PORT` (padrão 3000) e host `HOST` (padrão `0.0.0.0`).
  - Origem: `server.js:10-23`
  - Critério de pronto: uma exceção forçada registra o erro e derruba o processo.
  - Confiança: 🟢

- [ ] T-07, Carregar `.env.local` e depois `.env` de `process.cwd()`, sem sobrescrever variável já definida; aceitar comentários e aspas.
  - Origem: `server.js:51-93`
  - Critério de pronto: variável do ambiente prevalece; `.env.local` vem antes de `.env`.
  - Confiança: 🟢

- [ ] T-08, Importar `dist/server/index.js` com `import()` **sem `await` no topo**, guardando a promessa; falha ao carregar encerra com `exit 1`.
  - Origem: `server.js:95-107`
  - Critério de pronto: `require('./server.js')` sobe sem `ERR_REQUIRE_ASYNC_MODULE`.
  - Confiança: 🟢

- [ ] T-09, Servir estáticos antes do SSR: caminho normalizado dentro de `dist/client`, `Cache-Control` de 1 ano e `immutable` em `/assets/`, 300 s no resto, `HEAD` sem corpo, 15 tipos MIME fixos.
  - Origem: `server.js:29-49`, `:177-222`
  - Critério de pronto: `/assets/x.js` sai com cache imutável; `/../server.js` não escapa de `dist/client`; rota inexistente segue ao SSR.
  - Confiança: 🟢

- [ ] T-10, Converter a requisição Node em `Request` web (origem por `APP_ORIGIN`, senão `Host`, senão `localhost`; corpo por fluxo com `duplex: "half"`) e devolver a `Response` por `pipe`.
  - Origem: `server.js:109-175`
  - Critério de pronto: `POST` com corpo chega ao SSR; cabeçalhos repetidos são preservados; `APP_ORIGIN` inválido cai no fallback.
  - Confiança: 🟢

- [ ] T-11, Erro ao processar requisição: registrar e responder 500 em texto. **Reproduzir o legado** com `[DEBUG] Erro:` + pilha só se a decisão for manter; ver T-20.
  - Origem: `server.js:234-241`
  - Critério de pronto: erro forçado devolve 500 e registra no log.
  - Confiança: 🟢

- [ ] T-12, `boot.cjs`: envoltório CommonJS que faz `import("./server.js")`.
  - Origem: `boot.cjs`
  - Critério de pronto: `node boot.cjs` sobe o servidor.
  - Confiança: 🟢

### Workflow de deploy

- [ ] T-13, `.github/workflows/deploy.yml`: disparo em push na `main` e `workflow_dispatch`, `appleboy/ssh-action@v1.0.3`, porta 65002, limite de 15 min.
  - Origem: `deploy.yml:3-19`
  - Critério de pronto: push na `main` inicia o job; execução manual funciona.
  - Confiança: 🟢

- [ ] T-14, Script remoto: `git fetch` + `reset --hard origin/main`, link simbólico `.env`, `npm ci` com queda para `npm install`, `npm run build` guardando `BUILD_FAILED`.
  - Origem: `deploy.yml:21-36`
  - Critério de pronto: build falho não apaga o `dist/` em uso.
  - Confiança: 🟢

- [ ] T-15, Teste de carga com `require('./server.js')` em `PORT=3199` por 3 s; em falha, trocar `PassengerStartupFile` para `boot.cjs` no `.htaccess`.
  - Origem: `deploy.yml:37-46`
  - Critério de pronto: servidor saudável não altera o `.htaccess`; falha o altera.
  - Confiança: 🟢

- [ ] T-16, Diagnóstico no log (destino de `hbuilds/current`, datas dos `dist/server/index.js`, final de `console.log`, **nomes** das variáveis, nunca os valores), reinício por `tmp/restart.txt`, espera de 5 s, `GET /login` e `exit 1` ao final se `BUILD_FAILED`.
  - Origem: `deploy.yml:47-74`
  - Critério de pronto: o log traz o diagnóstico sem valores de segredo; build falho termina o job com erro.
  - Confiança: 🟢

### Aviso de nova versão

- [ ] T-17, `startVersionCheck`: primeira checagem em 15 s, depois a cada 5 min, ao voltar à aba e ao reconectar; ignorar em `BUILD_TIME === "dev"`; ler `/version.json?t=<agora>` com `no-store`; avisar uma vez por versão com marca em `localStorage` (`vp_version_notified_build`).
  - Origem: `src/lib/version-check.ts:12-37`, `:113-166`
  - Critério de pronto: `buildTime` diferente mostra o aviso uma única vez, mesmo com várias abas; `localStorage` indisponível não quebra.
  - Confiança: 🟢

- [ ] T-18, `clearSiteCacheAndReload`: limpar Cache Storage e service workers da origem, rebuscar a página e `/` com `cache: "reload"` lendo o corpo, e recarregar; não tocar em cookies, `localStorage` ou `sessionStorage`; recarregamento de segurança em 8 s.
  - Origem: `version-check.ts:64-111`, `:132-143`
  - Critério de pronto: o login SSO continua ativo após "Atualizar agora"; rede lenta não prende o usuário.
  - Confiança: 🟢

- [ ] T-19, `formatBuildTimeShort` e rodapé "Última atualização" do menu lateral (`null` para `"dev"` ou data inválida).
  - Origem: `version-check.ts:52-62`; `app-sidebar.tsx`
  - Critério de pronto: build real mostra `DD/MM/AA HH:MMh`; dev não mostra nada.
  - Confiança: 🟢

### Correções e melhorias (dependem de decisão)

- [ ] T-20, **(correção)** Não devolver a pilha de erro no corpo do 500: resposta genérica, pilha só no log.
  - Origem: lacuna 1 (`server.js:234-241`)
  - Critério de pronto: o corpo do 500 não contém caminhos nem pilha.
  - Confiança: 🟡

- [ ] T-21, **(melhoria)** Conferir, ao fim do workflow, se `hbuilds/current` avançou para o commit esperado (por exemplo, comparando `version.json` publicado com o commit do push).
  - Origem: lacuna 2 (`DEPLOY_HOSTINGER.md:7-28`)
  - Critério de pronto: workflow verde só se a versão publicada for a do commit.
  - Confiança: 🟡

- [ ] T-22, **(melhoria)** Falhar na subida, ou no workflow, se faltarem `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` ou `SUPABASE_SERVICE_ROLE_KEY`.
  - Origem: lacuna 6 (`env.ts:17-36`; incidente de 18/08/2026)
  - Critério de pronto: variável ausente impede a promoção do build em vez de produzir 500 em todas as páginas.
  - Confiança: 🟡

- [ ] T-23, **(melhoria)** Tirar do código o caminho e o usuário fixos da Hostinger (`build.mjs`, `deploy.yml`), tornando-os configuráveis.
  - Origem: lacuna 7
  - Critério de pronto: nenhum caminho de conta embutido nos scripts.
  - Confiança: 🟡

- [ ] T-24, **(melhoria)** Fazer backup do `.htaccess` antes de editá-lo e tornar `resolveStaticPath` robusto a prefixo (comparar com `clientDir + sep`).
  - Origem: lacunas 9 e 10 (`server.js:184`; `deploy.yml:37-46`)
  - Critério de pronto: falha do teste de `require` deixa cópia do arquivo; `dist/client-x` não passa na conferência.
  - Confiança: 🟡

## Tarefas de Teste

- [ ] TT-01, Build bem-sucedido gera `dist/client`, `dist/server/index.js` e `version.json` com `buildTime` e `commit` (ver `requirements.md`, Critérios de Aceitação).
- [ ] TT-02, Build com falha forçada restaura o `dist/` anterior e sai com o código do `vite`.
- [ ] TT-03, `resolveStaticPath`: `/`, `/assets/x.js`, `/../server.js` e `/%2e%2e/…` ficam dentro de `dist/client` ou retornam `null`.
- [ ] TT-04, `tryServeStatic`: cabeçalho de cache por prefixo `/assets/`, `HEAD` sem corpo, diretório não é servido como arquivo.
- [ ] TT-05, `toWebRequest`: ordem de decisão da origem (`APP_ORIGIN` válido, inválido, ausente com `Host`, ausente sem `Host`).
- [ ] TT-06, `require('./server.js')` não falha com `ERR_REQUIRE_ASYNC_MODULE` (simula o teste de carga do workflow).
- [ ] TT-07, `startVersionCheck`: aviso uma vez por versão, silêncio em `"dev"`, sem aviso quando o `buildTime` é igual (sem teste hoje; `clearSiteCacheAndReload` já é coberto por `src/lib/__tests__/version-check.test.ts`, lacuna 11).
- [ ] TT-08, `clearSiteCacheAndReload`: limpa caches e service workers, não toca em `localStorage` nem cookies, recarrega ao final.
- [ ] TT-09, Variável crítica ausente: `getSupabaseEnv()` lança erro; o 500 do SSR não vaza a pilha (depois de T-20).

## Tarefas de Migração de Dados

Não se aplica: a unit não possui tabelas nem dados persistentes. O único estado do navegador é a marca `vp_version_notified_build` no `localStorage`, descartável.

## Ordem Sugerida

1. **T-01 a T-05** (build): sem `dist/` e `version.json` nada mais pode ser testado.
2. **T-06 a T-12** (servidor): depende de `dist/server/index.js`; T-08 antes de T-09/T-10, porque o handler do SSR precisa estar carregado.
3. **T-17 a T-19** (aviso de versão): depende do `version.json` de T-05 e do `BUILD_TIME` de T-02.
4. **T-13 a T-16** (workflow): por último entre as tarefas de legado, pois exige servidor e build prontos e o acesso à Hostinger.
5. **T-20 a T-24** (correções): só após decisão sobre cada lacuna; T-20 e T-22 têm o maior efeito de segurança e de disponibilidade.
6. Bloqueio: T-13 a T-16 e T-21 não podem ser validados fora da Hostinger (painel, `.htaccess` e `PassengerAppRoot` não estão no repositório).

## Lacunas Pendentes (🔴)

1. 🔴 **Manter ou remover a pilha de erro no 500** (T-11 e T-20): é decisão de produto e de segurança.
2. 🔴 **Dois deploys concorrentes:** decidir se o workflow continua só como validação, se passa a publicar, ou se o painel deixa de usar o webhook; definir como provar a publicação (T-21).
3. 🔴 **SSH por senha:** decidir se migra para chave com usuário de menor privilégio e se o workflow deve continuar editando o `.htaccess`.
4. 🔴 **Sistema externo fora do repositório:** obter do administrador da Hostinger o `PassengerAppRoot`, o conteúdo do `.htaccess`, o fluxo exato do painel e a lista real das variáveis em produção.
5. 🔴 **Cabeçalhos de segurança, compressão, limite de corpo e rota de saúde:** confirmar se já existem no Passenger/`.htaccess` antes de decidir implementá-los em `server.js`.
