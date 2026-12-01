# central-eventos

> Spec `requirements.md` da unit **Central de Eventos (caixa de saída em modo sombra)**: publica o aviso de SLA vencido como evento de negócio na Central de Eventos (`vpsistema.com/eventos`, outro sistema), sem alterar o envio atual por WhatsApp (`database/037_central_eventos_outbox.sql`).
> Fonte lida por inteiro: `database/037_central_eventos_outbox.sql` (270 linhas). Conferidos por leitura/busca: `database/035_sla_breach_notifications.sql` (tabela `sla_notifications` e job de SLA), `database/028_whatsapp_notification_log.sql` (coluna `created_at`), `database/002_auth_roles_rls.sql` (`private.has_role`), `CHANGELOG.md:21`. Busca em `src/` e `supabase/`: **nenhum código da aplicação lê ou grava** `central_eventos_outbox`; a unit é 100 % SQL no banco.
> Fora do escopo (outras units): o job e a mensagem de SLA (`whatsapp-sla-links-rapidos`), o Monitor de SLA (`auditoria-e-logs`), a Central de Eventos em si e a função `eventos-ingest` (**outro sistema, fora do repositório**).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Padrão **outbox transacional** em Postgres. Cada vez que o job de SLA (migração 035) grava ou atualiza uma linha em `sla_notifications`, um *trigger* copia o fato para a tabela `central_eventos_outbox` como evento `requisicao.sla_vencida`. Um job do `pg_cron` roda **a cada minuto**, assina cada evento pendente com **HMAC-SHA256** e o envia por `pg_net` para a API `eventos-ingest` da Central, depois confere as respostas e tenta de novo com espera crescente. Está em **modo sombra**: o WhatsApp do SLA continua saindo como sempre; a Central só registra e simula, para comparação durante 7 dias úteis antes de qualquer troca. A função fica **desligada até o segredo ser cadastrado no Vault**. 🟢 (`037:1-24`; `CHANGELOG.md:21`)

## Responsabilidades

- Capturar cada aviso de SLA como evento na caixa de saída, sem nunca falhar o job de SLA. 🟢
- Montar um corpo de evento estável por chave de idempotência. 🟢
- Assinar e enviar eventos pendentes à Central, em lote de até 50 por minuto. 🟢
- Conferir as respostas HTTP e decidir entre entregue, repetir ou falha definitiva. 🟢
- Expor o estado da fila somente ao papel `admin` (leitura). 🟢
- Limpar eventos entregues há mais de 30 dias. 🟢

## Regras de Negócio

### Captura (trigger)

- **RN-01** — O trigger `central_outbox_sla` dispara **depois de `INSERT` ou `UPDATE`** em `sla_notifications`, por linha. Como o job de SLA usa `INSERT … ON CONFLICT DO UPDATE`, cada **novo aviso** (a cada 20 h ou mais por requisição+etapa) gera uma nova tentativa de evento. 🟢 (`:118-121`; `035:178`)
- **RN-02** — O trigger **nunca falha** a operação de origem: todo o corpo está em bloco com `exception when others` que vira apenas `WARNING`; o trigger sempre devolve `new`. **Consequência:** um erro na captura **perde o evento em silêncio** (só aparece no log do Postgres). 🟢 (`:73-112`) 🟡 alcance
- **RN-03** — O evento carrega: `ticket`, `titulo`, `etapa`, `requisitante_email` e `envio_legado` (último `status` de `whatsapp_notification_log` com `stage = 'REQUISITANTE_SLA_VENCIDO'` da requisição). Valores nulos são removidos (`jsonb_strip_nulls`). **Telefone não sai.** 🟢 (`:24`, `:74-106`)
- **RN-04** — `envio_legado` é lido do **registro mais recente da requisição**, não do aviso que acabou de originar o evento; a ordem de gravação do job (log antes de `sla_notifications`) é o que o torna coerente. 🟢 (`:80-86`; `035:165-178`) 🟡 depende da ordem
- **RN-05** — **Chave de idempotência:** `sla:<id da requisição>:<etapa normalizada>:<epoch inteiro de last_notified_at>`. A etapa é minúscula, sem acentos (`translate`) e só `[a-z0-9]` (a Central rejeita acentos; o caso `COTAÇÃO` → `cotacao` foi corrigido após teste). `UNIQUE` na coluna + `ON CONFLICT DO NOTHING` evitam duplicar o mesmo aviso. 🟢 (`:93-95`, `:108`)
- **RN-06** — Se `last_notified_at` ficar igual numa atualização que não muda o instante, a chave coincide e **nada novo é inserido**; se a requisição ou o perfil sumirem, `req` fica nulo e o evento sai com `ticket`, `titulo` e `numero` ausentes (o bloco não falha). 🟢 (`:100-106`) 🟡

### Publicação (pg_cron a cada minuto)

- **RN-07** — **Sem o segredo `central_eventos_segredo` no Vault, a função retorna sem fazer nada:** pode ser aplicada antes do segredo; enquanto isso a fila **só cresce** (pendente). 🟢 (`:205-209`)
- **RN-08** — A URL vem do segredo opcional `central_eventos_url`; **sem ele, usa um padrão fixo no código** (`https://ubdkoqxfwcraftesgmbw.supabase.co/functions/v1/eventos-ingest`). 🟢 (`:211-213`)
- **RN-09** — Cada execução: primeiro **confere** as respostas pendentes, depois seleciona até **50** eventos `pendente` com `proxima_tentativa_em <= now()` em ordem de `id`, com `FOR UPDATE SKIP LOCKED` (duas execuções concorrentes não pegam a mesma linha). 🟢 (`:215-223`)
- **RN-10** — O **corpo é fixado na 1ª tentativa** e reaproveitado: mesma chave → mesmo conteúdo. Formato: `{tipo, idempotency_key, ocorrido_em (UTC, ISO com Z), entidade {tipo, id, numero}, payload}`. 🟢 (`:224-233`)
- **RN-11** — **Assinatura:** cabeçalho `x-assinatura = sha256=` + HMAC-SHA256 em hexadecimal de `"<timestamp>.<corpo>"` com o segredo; `x-timestamp` = epoch em segundos **no momento de cada tentativa**; `x-origem = vprequisicoes`; timeout de 15 s. 🟢 (`:235-248`)
- **RN-12** — Após enviar, a linha vira `enviando`, guarda o `request_id` do `pg_net`, soma 1 em `tentativas`. 🟢 (`:250-254`)
- **RN-13** — **Faxina:** a cada execução (ainda que não haja o que enviar), apaga eventos `enviado` com `enviado_em` há mais de **30 dias**. Eventos em `falha` ou `pendente` **nunca são apagados**. 🟢 (`:257-259`)

### Conferência das respostas

- **RN-14** — Examina até 200 linhas `enviando` por execução e busca a resposta em `net._http_response` pelo `request_id`. 🟢 (`:136-139`)
- **RN-15** — **HTTP 2xx** → `enviado` (grava `enviado_em`, limpa o erro). 🟢 (`:159-162`)
- **RN-16** — **HTTP 400, 401, 403, 404 ou 413** → `falha` **definitiva**, com `ultimo_erro` (até 500 caracteres, com o corpo da resposta). Fica visível na tabela, mas **não há alerta**. 🟢 (`:163-167`)
- **RN-17** — **Outros códigos ou erro de rede** (inclui 408, 409, 429, 5xx): se `tentativas >= 8` → `falha` ("desistiu após N tentativas"); senão volta a `pendente` com espera de **tentativas² minutos** (1, 4, 9, 16, 25, 36, 49 min). 🟢 (`:168-181`)
- **RN-18** — **Sem resposta** do `pg_net` (não chegou ou foi expurgada): só age depois de **10 min** parado em `enviando`; então repete (`pendente`, `proxima_tentativa_em = now()`) ou, com 8 tentativas, vira `falha`. 🟢 (`:141-157`)
- **RN-19** — Máximo de **8 tentativas** por evento; o tempo total de espera acumulada nas esperas crescentes é de cerca de 2,3 h. 🟢 (`:144`, `:168`; soma 1+4+…+49 = 140 min) 🟡 aritmética

### Acesso e segurança

- **RN-20** — A tabela tem **RLS** com uma única política: `SELECT` para `authenticated` **apenas se `private.has_role('admin')`**; sem política de escrita e sem `grant` de escrita: só as funções `SECURITY DEFINER` escrevem. 🟢 (`:49-59`)
- **RN-21** — As três funções são `SECURITY DEFINER` com `search_path = public, private` e `REVOKE ALL FROM PUBLIC`; só `central_eventos_publicar` recebe `GRANT EXECUTE` a `postgres`. 🟢 (`:116`, `:186`, `:263-264`)
- **RN-22** — O **segredo HMAC nunca entra no arquivo nem no git** (Vault); o mesmo valor deve ser cadastrado na Central como `eventos_hmac_vprequisicoes`. 🟢 (`:19-22`; `CHANGELOG.md:21`)
- **RN-23** — Os eventos levam **dado pessoal**: e-mail do requisitante, ticket e título (que é texto livre digitado pelo usuário). 🟢 (`:24`, `:100-106`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Registrar cada aviso de SLA como evento na caixa de saída | Must | Inserir/atualizar `sla_notifications` cria linha `pendente` com chave única |
| RF-02 | Nunca impedir o aviso de SLA por falha na captura | Must | Erro no trigger vira `WARNING` e o job de SLA continua |
| RF-03 | Enviar eventos à Central com assinatura HMAC | Must | Evento recebido e validado pela Central |
| RF-04 | Não duplicar o mesmo fato | Must | Mesma requisição, etapa e instante geram uma só linha |
| RF-05 | Repetir falhas temporárias com espera crescente, até 8 vezes | Must | Erro 5xx volta a `pendente` com espera de n² minutos |
| RF-06 | Tratar rejeições definitivas como falha visível | Should | 400/401/403/404/413 viram `falha` com texto do erro |
| RF-07 | Operar desligado até o segredo existir | Must | Sem segredo, a função não envia e não falha |
| RF-08 | Dar ao admin leitura do estado da fila | Should | Admin lista a tabela; demais papéis veem vazio |
| RF-09 | Limpar eventos entregues após 30 dias | Could | Entregues antigos são removidos |
| RF-10 | Comparar com o WhatsApp durante o modo sombra | Should | Evento leva `envio_legado` para cruzar com o envio real |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Confiabilidade | Entrega "ao menos uma vez" com idempotência por chave | `:29`, `:108` | 🟢 |
| Confiabilidade | Captura nunca derruba o fluxo de origem, ao custo de perder eventos em silêncio | `:73-112` | 🟢 |
| Segurança | Autenticação por HMAC com carimbo de tempo; segredo no Vault | `:235-236`, `:205-206` | 🟢 |
| Segurança | RLS: só admin lê; escrita só por função `SECURITY DEFINER` | `:49-59` | 🟢 |
| Privacidade | Telefone não sai; e-mail e título saem | `:24` | 🟢 |
| Desempenho | Lote de 50 por minuto (≈ 3 000 por hora) e conferência de 200 | `:221`, `:137` | 🟢 |
| Concorrência | `FOR UPDATE SKIP LOCKED` evita envio duplo entre execuções | `:222` | 🟢 |
| Observabilidade | Estado e último erro na tabela; sem alerta, métrica nem tela | `:34-43` | 🟢 |
| Operabilidade | Pode ser aplicada antes do segredo; configuração manual no editor SQL | `:19-22`, `:207` | 🟢 |
| Testabilidade | Sem teste versionado; teste manual em branch descartável relatado no CHANGELOG | `CHANGELOG.md:21` | 🟡 |

> Inferido a partir do código. Validar com quem administra a Central.

## Critérios de Aceitação

```gherkin
Dado o segredo central_eventos_segredo cadastrado no Vault
  E um novo aviso de SLA gravado em sla_notifications para a etapa "COTAÇÃO"
Quando o trigger e depois o job de um minuto rodam
Então existe um evento requisicao.sla_vencida com chave "sla:<id>:cotacao:<epoch>"
  E ele é enviado com x-assinatura válida e passa a "enviado" ao receber HTTP 200

Dado o mesmo aviso reprocessado (mesma requisição, etapa e instante)
Quando o trigger dispara de novo
Então nenhuma linha nova é criada

Dado a Central respondendo HTTP 503
Quando a conferência roda após a 1ª tentativa
Então o evento volta a "pendente" com espera de 1 minuto
  E após 8 tentativas vira "falha" com a mensagem "desistiu após 8 tentativas"

Dado a Central respondendo HTTP 401
Quando a conferência roda
Então o evento vira "falha" de imediato, com o texto do erro   # sem alerta, ver lacuna 4

Dado o segredo ainda não cadastrado
Quando o job de um minuto roda
Então nada é enviado e a fila apenas acumula eventos pendentes

Dado um usuário com papel diferente de admin
Quando consulta central_eventos_outbox
Então não vê nenhuma linha

Dado um erro ao ler a requisição dentro do trigger
Quando um aviso de SLA é gravado
Então o aviso é gravado, o evento não é criado e só há um WARNING no log   # ver lacuna 2
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Não falhar o job de SLA | Must | O WhatsApp é o canal em produção; a Central é sombra |
| Idempotência e assinatura | Must | Evita duplicatas e autentica a origem |
| Retentativa com espera crescente | Must | Tolera a Central fora do ar |
| Desligado sem segredo | Must | Permite aplicar a migração com segurança |
| Falha visível na tabela | Should | Diagnóstico durante a sombra |
| Faxina em 30 dias | Could | Controla o tamanho da tabela |

> Prioridade inferida pelo desenho (modo sombra, não afeta produção).

## Lacunas e Riscos

1. 🔴 **Evento "sombra" perde captura em silêncio:** erro dentro do trigger só vira `WARNING`; sem fila de reconciliação, a comparação de 7 dias pode parecer correta com dados faltando.
2. 🔴 **Falhas definitivas e fila parada sem alerta:** `falha` (inclusive 401 por segredo errado) e acúmulo de `pendente` só se veem consultando a tabela; nenhuma tela, métrica ou aviso.
3. 🔴 **Segredo e URL fora do repositório:** o valor do segredo e a existência de `central_eventos_segredo` em produção **não são verificáveis** aqui; se faltar, a integração fica desligada sem sinal.
4. 🟡 **URL padrão fixa no código** (projeto Supabase da Central) usada quando o segredo de URL não existe.
5. 🟡 **Só um tipo de evento** (`requisicao.sla_vencida`); a captura depende de `sla_notifications`, que existe só para o SLA do WhatsApp; os demais fatos de negócio (criada, aprovada, comprada…) **não são publicados**.
6. 🟡 **Modo sombra sem critério de comparação versionado:** o corte de 7 dias úteis e a regra para trocar o WhatsApp pela Central estão no CHANGELOG, não em código ou tarefa; não há consulta pronta para cruzar `envio_legado` × entrega.
7. 🟡 **Conferência e faxina acopladas ao publicar:** ambas só rodam dentro de `central_eventos_publicar`, que sai cedo sem segredo; se o segredo for removido depois, eventos em `enviando` ficam sem conferência e a faxina para.
8. 🟡 **Dependência do `pg_net` e da retenção de `net._http_response`:** resposta expurgada antes da conferência faz o evento reenviar (a idempotência da Central o descarta, mas conta tentativa); a política de retenção do `pg_net` não está documentada.
9. 🟡 **Dado pessoal** (e-mail, título livre) enviado a outro sistema; base legal e retenção na Central não documentadas.
10. 🟡 **`cron.schedule` não idempotente:** reaplicar a migração com o mesmo nome atualiza o job (comportamento do `pg_cron` recente), mas em versões antigas pode duplicar; a migração também **não remove** o trigger/job ao desligar.
11. 🔴 **Cobertura:** a Central (`eventos-ingest`, contrato do corpo, validação de chave) é outro sistema; a unit é `partial`; sem teste versionado; estado real em produção (segredo cadastrado? eventos entregues?) desconhecido.

## Rastreabilidade de Código

| Arquivo | Função / Objeto | Cobertura |
|---------|-----------------|-----------|
| `database/037_central_eventos_outbox.sql` | tabela `central_eventos_outbox`, índice `central_eventos_outbox_fila_idx`, política `central_eventos_outbox_select_admin` | 🟢 |
| `database/037_central_eventos_outbox.sql` | `private.central_outbox_sla()` e trigger `central_outbox_sla` | 🟢 |
| `database/037_central_eventos_outbox.sql` | `private.central_eventos_conferir()` | 🟢 |
| `database/037_central_eventos_outbox.sql` | `private.central_eventos_publicar()` e job `central-eventos-publicar` | 🟢 |
| `database/035_sla_breach_notifications.sql` | `sla_notifications`, `sla_check_and_notify` (origem do evento) | 🟢 |
| `database/028_whatsapp_notification_log.sql` | `whatsapp_notification_log` (origem de `envio_legado`) | 🟢 |
| `CHANGELOG.md` | entrada do modo sombra | 🟢 |
