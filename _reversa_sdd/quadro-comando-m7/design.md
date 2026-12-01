# quadro-comando-m7, Design Técnico

> Spec `design.md` da unit **M7 — Quadro de Comando**: o COMO.
> Fontes lidas: `src/features/comando/*` (por inteiro), `src/routes/comando.tsx` (por inteiro), `database/015_comando_quadro_pedidos.sql` (por inteiro), `src/features/pdf/client.ts:106-160` (`renderHtmlToPdfBlob`), `src/routes/__root.tsx:158-185` (rota pública), e de `src/routes/pedido-comando.$token.tsx` os trechos `:45-256`, `:258-343`, `:354-520`, `:522-840`, `:966-1100` (só as chamadas de upload) e `:1564-1582`. **Não li** o JSX dos campos das etapas 2 a 8.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rotas

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/comando` | `src/routes/comando.tsx` | Sessão obrigatória (shell do app) | Título "M7 Quadro de Comando — VPRequisições"; item "M7 - Quadro Comando" na sidebar 🟢 (`app-sidebar.tsx:47`) |
| `/pedido-comando/$token` | `src/routes/pedido-comando.$token.tsx` | **Pública**, sem sessão | `meta robots noindex,nofollow`; `__root.tsx` devolve só `<Outlet />`, sem sidebar 🟢 (`:162-177`) |

### Server functions públicas (`features/comando/api.ts`, service role)

| Função | Método | Entrada (zod) | Saída | Erros |
|--------|--------|---------------|-------|-------|
| `getPedidoPublico` | GET | `{ token: string(min 10) }` | `{ pedido, anexos }` | não encontrado; `rascunho`; expirado 🟢 |
| `enviarRespostasPublico` | POST | `{ token, respostas: record(unknown) }` | `{ ok: true }` | não encontrado; `rascunho`; expirado; já respondido 🟢 |
| `uploadAnexoPublico` | POST | `{ token, secao(≤50), fileName(≤200), mimeType(≤100), base64Content }` | `{ anexo }` | não encontrado; expirado; respondido; > 10 MB; falha do Storage 🟢 |
| `removerAnexoPublico` | POST | `{ token, anexoId: string }` | `{ ok: true }` | não encontrado; respondido 🟢 |
| `enviarWhatsAppComando` | POST | `{ telefone(min 8), texto(1..4000) }` | `{ ok: true }` | `Gateway WhatsApp: <detalhe>` 🟢 |

Nenhuma delas confere sessão; a única credencial é o `token`. 🟢 `enviarWhatsAppComando` nem isso.

### Funções do painel (`features/comando/client.ts`, `supabaseBrowser`, RLS)

| Símbolo | Efeito | Observação |
|---------|--------|------------|
| `listComandoPedidos(status?)` | `SELECT *` ordenado por `created_at` desc | Sem paginação; a tela filtra de novo no cliente 🟢 |
| `getComandoPedidoDetalhe(id)` | `pedido`, `anexos`, `auditoria` em paralelo | 🟢 |
| `createComandoPedido(input)` | `INSERT` com `status='rascunho'`, `.select().single()` | `created_by` **não é enviado**; o banco não tem `default auth.uid()`, então fica `null` 🟢 (`015.sql`, `client.ts:52-61`) |
| `marcarComandoPedidoEnviado(id, userId)` | `UPDATE` `enviado*` e `expires_at`; `INSERT` auditoria `enviado` | O resultado do `INSERT` de auditoria **não é conferido** 🟢 (`:88-91`) |
| `reabrirComandoPedido(id, userId)` | `UPDATE` `status='enviado'`, `reaberto_*`, `expires_at`; `INSERT` auditoria `reaberto` | Idem 🟢 |
| `excluirComandoPedido(id)` | `DELETE` | Sem chamador 🟢 |
| `comandoPublicUrl(token)` | `<origin>/pedido-comando/<token>` | Fora do navegador usa `https://maroon-dove-178367.hostingersite.com` 🟢 |
| `comandoWhatsAppMessage(url, numero)` / `comandoWhatsAppLink(tel, url, numero)` | Texto e link `wa.me` | 🟢 |

### Modelo de dados (migração `015`) 🟢

| Tabela | Campos relevantes |
|--------|-------------------|
| `comando_pedidos` | `id`, `numero_documento` (único, `QC-AAAA-NNNN`), `token` (único, `encode(gen_random_bytes(24),'hex')`), `status` (enum), `cliente_nome`, `cliente_telefone`, `cliente_email`, `projeto_numero`, `observacoes_internas`, `respostas jsonb default '{}'`, `requisition_id` (FK, `on delete set null`), `created_by`, `created_at`, `updated_at`, `enviado_at/by`, `visualizado_at`, `respondido_at`, `expires_at`, `reaberto_at/by` |
| `comando_anexos` | `id`, `pedido_id` (FK cascade), `secao`, `file_path`, `file_name`, `file_size`, `mime_type`, `created_at` |
| `comando_auditoria` | `id`, `pedido_id` (FK cascade), `evento text`, `ip`, `user_agent`, `created_at` |

Enum `comando_pedido_status`: `rascunho`, `enviado`, `visualizado`, `respondido`. Índices em `status`, `token` e `pedido_id`. Trigger `set_updated_at` em `comando_pedidos`. 🟢

`comando_auditoria.evento` é **texto livre**; os cinco valores do tipo TypeScript (`criado`, `enviado`, `visualizado`, `respondido`, `reaberto`) não têm restrição no banco. 🟢

RLS: as três tabelas têm uma política `for all to authenticated using (true) with check (true)`. Nenhuma política para `anon`. 🟢

Storage: bucket `comando-anexos`, **privado**, `file_size_limit = 10485760`, `allowed_mime_types` = `image/jpeg`, `image/png`, `image/webp`, `application/pdf`; política de leitura `Authenticated users can read comando anexos`; **sem** política de escrita (a escrita só ocorre pelo service role). 🟢

### Forma de `respostas` (JSONB, uma chave por seção) 🟢

As chaves de seção são as de `COMANDO_SECOES`; os campos de cada seção são os do estado do formulário (camelCase), gravados como vieram:

| Seção | Campos (estado do formulário) |
|-------|-------------------------------|
| `comerciais` | `vendedor`, `solicitante`, `empresa`, `qtdProduto`, `qtdParadas`, `dataSolicitacao`, `observacoesGerais` |
| `motor` | `tipo`, `potencia`, `tensao`, `corrente`, `frequencia`, `rotacao`, `velocidade`, `tensaoFreio`, `tipoFreio` |
| `encoder` | `possui`, `tipo`, `ppr`, `pprCustom`, `modelo`, `infoAdicional`, `modeloOfertado` |
| `botoeira` | `botCab`, `nomenclaturaVidro`, `nomenclaturaInox`, `inoxBotao`, `inoxLogo`, `capacidade`, `passageiros`, `cabParadas`, `cabModeloSelecionado`, `displayPorta`, `displayMat`, `qtdDisplays`, `botSemDisp`, `botSemMat`, `bsdQtd`, `bsdDir`, `bsdDes`, `botComDisp`, `botComMat`, `bcdTotalPav`, `bcdQtdT`, `bcdQtdB`, `bcdQtdM` |
| `porta_cabina` | `possui`, `qtdPortas`, `modeloOperador`, `tensaoModulo`, `acionamento`, `abertura` |
| `porta_pavimento` | `possui`, `qtdPavimentos`, `acionamento`, `modeloReferencia`, `observacoes` |
| `distancias` | `quadroFuroLaje`, `ultimaAltura`, `percursoTotal`, `alturaPoco`, `alturaCabina`, `caboManobra`, `andares` (objeto `{"1":"…","2":"…"}`) |
| `observacoes` | `detalhes` |

Todos os valores são **texto** (inclusive números e `sim`/`nao`); `andares` é um objeto aninhado. O envio manda **todos os campos de todas as seções**, preenchidos ou não, mesmo os de blocos que o cliente marcou "não" (ex.: `encoder.tipo` de um encoder que o cliente disse não ter). 🟢 (`:702-711`) 🟡 O que acontece com campos escondidos por uma resposta "não" não foi verificado no JSX.

### Opções fechadas do formulário 🟢 (`:258-330`)

`SIM_NAO` (`sim`, `nao`); material (`vidro`, `inox`); motor (`gearless` "PM Gearless — Síncrono", `inducao` "Indução — Assíncrono"); freio (`CA`, `CC`); encoder (`sincos`, `uvw`, `incremental`) e PPR (`512`, `1024`, `2048`, `4096`, `8192`, mais `outro`); três modelos de encoder ofertados (texto fixo no código); botoeira de cabina (`vidro` "Vidro Preto", `inox`); botão inox (`BAS240`, `MA2J03`); modelos de cabina (`vidro`: `BCG401 Black Series`; `inox`: `SEAD10-CG`, `BCG491`, `BCGCM001`); quantidade de portas (`1`, `2`); acionamento da porta (`vvvf`, `rampa`, `manual`); abertura (`direita`, `esquerda`, `central`); acionamento do pavimento (`automatica`, `eixo_vertical`, `manual`).

Os códigos de produto (`EI53C9.25-2048-SA5N2TH`, `BCG491` etc.) são **constantes de código**: mudar o catálogo exige novo deploy. 🟢

## Fluxo Principal

### A. Criar e enviar (painel)

1. "Novo Pedido" abre o diálogo; `handleCreate` valida nome e telefone. (`comando.tsx:249-259`)
2. `createComandoPedido` insere `rascunho`; o banco gera número e token. Toast "Pedido criado!" com o número; recarrega a lista e abre o detalhe. (`:260-273`)
3. "Enviar via WhatsApp": se `rascunho`, `marcarComandoPedidoEnviado` (status `enviado`, prazo de 7 dias, auditoria `enviado`). (`:297-305`)
4. Monta a URL e a mensagem; tenta `enviarWhatsAppComando`; em falha, `toast.info` e `window.open(wa.me…)`. (`:306-322`)

### B. Responder (página pública)

1. `getPedidoPublico({ token })`: busca por `token`, recusa `rascunho` e expirado; se `enviado`, faz `PATCH` para `visualizado` e grava auditoria com IP e user-agent; devolve pedido e anexos. (`api.ts:83-110`)
2. A página mescla `respostas` salvas sobre os padrões; `respondido` mostra "Formulário já respondido", senão abre o formulário na etapa 1. (`pedido-comando.$token.tsx:545-572`)
3. Cada etapa chama `validateStep`; "Próximo" só avança se válida; os botões de etapa só voltam. (`:625-685`)
4. Efeitos derivados atualizam `caboManobra` e as paradas da botoeira em tempo real. (`:574-611`)
5. Anexos sobem na hora, a cada arquivo (`FileUploadField`), antes do envio final. (`:433-455`)
6. Na última etapa, `handleSubmit` revalida só ela e chama `enviarRespostasPublico` com as 8 seções. A página passa a "Recebemos suas respostas!". (`:695-720`)
7. `enviarRespostasPublico` recusa `rascunho`, expirado e `respondido`; faz `PATCH` (`respostas`, `respondido`, `respondido_at`) e grava a auditoria `respondido`. (`api.ts:121-146`)

```mermaid
stateDiagram-v2
  [*] --> rascunho: createComandoPedido
  rascunho --> enviado: "Enviar via WhatsApp" (+7 dias)
  enviado --> visualizado: cliente abre o link
  visualizado --> respondido: cliente envia respostas
  enviado --> respondido: envia sem abrir? (só se a abertura não gravou)
  respondido --> enviado: "Reabrir para o cliente" (+7 dias)
```

🟡 A transição `enviado → respondido` direta só ocorreria se o `PATCH` de `visualizado` falhasse; o código não a impede.

### C. Ver, reabrir e baixar PDF (painel)

1. `openDetail` carrega pedido, anexos e auditoria; o diálogo mostra cabeçalho, ações, histórico, respostas por seção e anexos por seção. (`comando.tsx:219-236`, `:582-755`)
2. Anexos: link assinado de 3600 s por arquivo (`StorageDownloadLink`). (`:115-151`)
3. "Reabrir para o cliente" (só `respondido`): `reabrirComandoPedido`, recarrega lista e detalhe. (`:354-371`)
4. "Baixar PDF" (só `respondido`): `generateComandoPdf` → URLs assinadas de 300 s para imagens → `buildComandoPdfHtml` → `renderHtmlToPdfBlob` → download de `<número>-quadro-comando.pdf`. (`:330-346`, `pdf.ts:21-36`)

## Fluxos Alternativos

- **Token curto ou inexistente:** o zod exige pelo menos 10 caracteres; abaixo disso a chamada falha na validação (mensagem técnica do zod, não a do negócio); token longo mas desconhecido devolve "Formulário não encontrado. Verifique o link recebido." 🟢 (`api.ts:84`, `:90`)
- **Gateway fora do ar:** `wa.me` com a mensagem pronta. 🟢
- **Perda de sessão no painel:** `user?.id` ausente bloqueia "Enviar" (rascunho) e "Reabrir" com "Usuário não autenticado." 🟢 (`comando.tsx:298-301`, `:356-359`)
- **Anexo em pedido `rascunho`:** o upload é aceito (o código não confere esse status), embora a página pública nunca abra um `rascunho`. 🟢 (`api.ts:163-169`)
- **Anexo grande:** recusado na tela (> 10 MB) e de novo no servidor. 🟢
- **Anexo de tipo não permitido:** passa pela tela e pelo servidor e falha no Storage (`Falha ao enviar arquivo: <texto bruto>`). 🟡
- **Resposta repetida em corrida:** duas abas enviando juntas gravam duas vezes; a última vence e gera dois eventos `respondido`. 🟡
- **Pedido reaberto com anexos:** os anexos anteriores continuam e aparecem de novo, com opção de remover (o pedido não está mais `respondido`). 🟢 (`api.ts:222`)
- **Seção ou chave desconhecida em `respostas`:** o painel e o PDF só mostram as seções de `COMANDO_SECOES`; o resto fica no banco, invisível. 🟢
- **Respostas legadas ou incompletas:** `mergeSection` ignora chaves desconhecidas e usa o padrão nas faltantes. 🟢

## Dependências

- **Supabase** (`supabaseBrowser`, `supabaseRest`, Storage): tabelas `comando_*` e bucket `comando-anexos`. 🟢
- **`@/lib/env` (`getSupabaseEnv`)**: URL e `serviceRoleKey` para o upload e a remoção no Storage; lança erro se faltarem variáveis (incidente de 2026-08-18; ver `deploy-e-build`). 🟢
- **Gateway Evolution (WhatsApp)**: `EVOLUTION_URL`, `EVOLUTION_APIKEY`, `EVOLUTION_INSTANCE`, com padrões embutidos. Unidade `vpclick`/`whatsapp-sla-links-rapidos` usa **outra** integração; M7 tem a sua. 🟢 (`api.ts:47-53`)
- **`features/pdf/client.ts::renderHtmlToPdfBlob`**: reaproveitado pelo PDF do M7; `buildHtml()` de requisições **não** é usado. 🟢
- **`auth-context` (`useAuth`)**: só `user.id`. 🟢
- **`@tanstack/react-start/server`**: `getRequestIP({ xForwardedFor: true })` e `getRequestHeader('user-agent')`. 🟢
- **`zod`**, **`date-fns` (`ptBR`)**, **`sonner`**, `lucide-react`, componentes de UI (`Dialog`, `Table`, `Card`, `Progress`, `Input`, `Textarea`, `Label`). 🟢
- **`features/comando/types.ts::JsonValue`** é importado por `features/approvals/{api,client}.ts` e `features/purchases/{api,client}.ts`: M7 e o fluxo de aprovação/compra compartilham um tipo (acoplamento de tipo, não de dados). 🟢
- **Nenhuma dependência** de `requisitions`, `audit_logs`, `vpclick`, notificações V1 ou do SLA. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Módulo separado de M1 a M6, com tabelas e rota pública próprias (ADR-011) | `015.sql`, `api.ts`, `__root.tsx:162-177` | 🟢 |
| Página pública protegida só por token de 192 bits, gerado no banco | `015.sql` (`gerar_token_comando`) | 🟢 |
| Acesso público por server function com service role, sem policy `anon` (ADR-002) | `api.ts:1-5`, comentário do bucket em `015.sql` | 🟢 |
| `respostas` em JSONB livre, uma chave por seção, "para evoluir o formulário sem migração" | `types.ts:49-53`, `015.sql` | 🟢 |
| Validação só no cliente, por etapa; o servidor confia no JSON | `pedido-comando.$token.tsx:625-672`, `api.ts:116-119` | 🟢 |
| Expiração por data (`expires_at`), renovada ao enviar e ao reabrir, não ao reenviar | `client.ts:70-121`, `comando.tsx:297-322` | 🟢 |
| Upload em base64 por server function (10 MB), em vez de URL assinada de upload | `api.ts:150-212` | 🟢 |
| Auditoria do cliente com IP e user-agent, gravada pelo servidor; auditoria do vendedor gravada pelo navegador | `api.ts:20-37`, `client.ts:88-91`, `:115-118` | 🟢 |
| Cálculo do "cabo de manobra" = soma de 5 distâncias + 10000 mm, no cliente | `pedido-comando.$token.tsx:588-611` | 🟢 |
| Limite de paradas por tipo de botoeira (vidro 10, inox 21) | `:578` | 🟢 |
| Catálogo de produtos (encoders, botoeiras, botões) embutido no código | `:265-330` | 🟢 |
| Fallback `wa.me` quando o gateway falha | `comando.tsx:309-322` | 🟢 |
| PDF 100% no navegador, em iframe oculto (ADR-010) | `pdf.ts`, `pdf/client.ts:106-160` | 🟢 |
| Respostas e rótulos do PDF vêm das chaves, sem dicionário de rótulos próprio | `format.ts`, `pdf-template.ts:79-96` | 🟢 |
| Filtro por status duplicado: o servidor aceita `status`, a tela carrega tudo e filtra | `client.ts:11-24`, `comando.tsx:205-208` | 🟢 |

## Estado Interno

- **Painel (`ComandoPage`):** lista (`pedidos`, `loading`, `statusFilter`); criação (`createOpen`, `createAttempted`, `isSubmitting`, cinco campos); detalhe (`detailId`, `detailLoading`, `detailPedido`, `detailAnexos`, `detailAuditoria`, `detailActionLoading`, `pdfLoading`). Derivados por `useMemo`: `counts`, `filteredPedidos`, `anexosBySecao`. 🟢 (`:156-208`, `:382-391`)
- **Página pública:** `pageStatus` (`loading`, `error`, `form`, `already`, `success`), `errorMessage`, `pedido`, `anexos`, `step`, `submitting`, oito estados de seção. **Não** usa `sessionStorage` nem `localStorage`. 🟢 (`:529-543`)
- **Servidor:** sem estado em memória; tudo no banco e no Storage. 🟢
- **Efeitos:** (1) carga por `token`; (2) paradas da botoeira por `qtdParadas` e `botCab`; (3) `caboManobra` por cinco distâncias; (4) rolagem ao trocar de etapa. Dois deles chamam `setState` de seção a cada mudança, com `eslint-disable react-hooks/exhaustive-deps`. 🟢 (`:574-611`, `:687-693`)
- **`ObjectURL`:** `FileUploadField` cria `URL.createObjectURL` para a prévia e **não a libera**. 🟢 (`:439`)

## Observabilidade

- Painel: `console.warn("[comando] envio direto falhou, abrindo wa.me:", …)`; o resto vira `toast` (`friendlySupabaseError` ou a mensagem do `Error`). 🟢
- Página pública: erros viram `toast`; carga que falha mostra a mensagem do servidor na tela. 🟢
- Servidor: **sem logs**; erros viram `Error` e voltam ao cliente com o texto do gateway ou do Storage. 🟢
- Rastro do negócio: `comando_auditoria` (`enviado`, `visualizado`, `respondido`, `reaberto`) com IP e user-agent só nos eventos do cliente; não há `criado`, nem ator (`user_id`) em nenhum evento. 🟢
- Não há métrica de uso, tempo de resposta do cliente nem taxa de expiração. 🟡

## Riscos e Lacunas

- 🔴 **WhatsApp sem sessão:** `enviarWhatsAppComando` é chamável por qualquer um que conheça a rota (`/_serverFn/...`), manda qualquer texto a qualquer número, pelo número da empresa, e o padrão do código traz URL, chave e instância. Usar a chave `<chave padrão fixa no código>` em produção seria um segredo exposto no repositório. 🟢 (`api.ts:47-79`)
- 🔴 **Escape ausente no PDF (caminho confirmado, exploração não testada):** `buildComandoPdfHtml` insere valores de `respostas` e `file_name` (preenchidos por um cliente sem login) no HTML sem escapar; `renderHtmlToPdfBlob` escreve esse HTML com `doc.write` num iframe **sem `sandbox`**, que herda a origem do app, onde estão a sessão do Supabase do vendedor. Um valor como `<img src=x onerror=…>` tende a executar ao clicar em "Baixar PDF". 🟢 (`pdf-template.ts:40-111`, `pdf/client.ts:114-126`) 🟡 execução não reproduzida.
- 🔴 **RLS aberta:** qualquer usuário autenticado altera e apaga qualquer pedido; `created_by` nem é preenchido na criação. 🟢
- 🔴 **Servidor sem validação de conteúdo:** `respostas` aceita qualquer JSON, de qualquer tamanho (limite só do corpo da requisição); o cliente pode gravar campos fora do formulário, que o painel ignora e o PDF ignora. 🟢
- 🟡 **ADRs e `code-analysis.md` contradizem a migração:** o ADR-011, o ADR-016 e o `code-analysis.md` (L8) dizem que o bucket `comando-anexos` não está em `database/`; a migração `015` do repositório **o cria**. Pode ser que a produção difira (ADR-016: mudanças aplicadas direto na produção). Conferir o bucket real e corrigir os documentos. 🟢 (`015.sql`) 🔴 (produção não consultada)
- 🟡 **Prazo vencido não é visível ao reenviar:** a lista mostra "Expira em", sem destaque de vencido; reenviar não renova (RN-05). 🟢
- 🟡 **Auditoria sem ator no painel:** `enviado` e `reaberto` não gravam quem agiu na tabela de auditoria (só `enviado_by` e `reaberto_by` no pedido, sobrescritos a cada ciclo). 🟢
- 🟡 **Falha de auditoria derruba o evento já feito:** em `getPedidoPublico` e `enviarRespostasPublico` o `PATCH` ocorre antes do `INSERT` de auditoria; se este falhar, o cliente vê erro com o pedido já `respondido`, e a página pública mostra "já respondido" na próxima abertura. 🟡 (`api.ts:96-101`, `:133-143`; `supabaseRest` provavelmente lança em erro, não li `supabase-rest.ts`)
- 🟡 **Sem rascunho do cliente:** nada persiste entre etapas (RN-25); formulário com dezenas de campos e uma sessão de celular que cai perde tudo. 🟢
- 🟡 **Revalidação só da etapa final:** quem volta a etapas anteriores e apaga um obrigatório ainda envia. 🟢 (`:695-698`)
- 🟡 **Campos de blocos "não" também são enviados:** dados residuais de uma resposta anterior ficam em `respostas` e no PDF. 🟡
- 🟡 **`humanizeKey` com camelCase:** `qtdParadas` vira "Qtdparadas"; valores de rádio saem crus. 🟢 (`format.ts:6-13`)
- 🟡 **Upload em base64:** até 10 MB viram cerca de 13,3 MB no corpo; o limite do corpo da server function e do Passenger não foi conferido. 🟡
- 🟡 **Tipo de arquivo:** a tela anuncia "PNG · JPG · WEBP" como texto padrão (o `accept` pode variar por campo); o servidor não valida; o bucket aceita PDF. 🟡
- 🟡 **Remoção de anexo não confere o `DELETE` do Storage** e não confere expiração; arquivo órfão ou remoção após o prazo. 🟢 (`api.ts:214-244`)
- 🟡 **`ObjectURL` sem `revokeObjectURL`** nas prévias. 🟢
- 🟡 **Domínio de fallback do link** (`maroon-dove-178367.hostingersite.com`) pode estar desatualizado. 🟡
- 🟡 **Paginação:** a lista carrega tudo; cresce sem limite. 🟢
- 🔴 **Sem testes** de M7 (rota, server functions ou PDF). 🟢
- 🔴 **Cobertura:** o JSX dos campos das etapas 2 a 8 (`:840` a `:1427`) e os campos escondidos por respostas "não" não foram lidos; esta spec descreve o estado e as regras, não cada campo na tela.
