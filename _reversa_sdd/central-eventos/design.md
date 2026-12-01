# central-eventos, Design Técnico

> Spec `design.md` da unit **Central de Eventos (caixa de saída em modo sombra)**: o COMO.
> Fonte lida por inteiro: `database/037_central_eventos_outbox.sql`. Conferidos: `database/035` (origem do evento), `database/028` (log do WhatsApp), `database/002` (`private.has_role`). A Central e a função `eventos-ingest` são **outro sistema, fora do repositório**.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

Não há API HTTP nem código TypeScript. A interface é de banco de dados e de saída HTTP.

### Objetos de banco 🟢

| Objeto | Tipo | Quem usa |
|--------|------|----------|
| `public.central_eventos_outbox` | tabela | trigger (grava), publicar/conferir (atualizam), admin (lê) |
| `central_eventos_outbox_fila_idx` | índice `(status, proxima_tentativa_em)` | seleção da fila |
| `central_eventos_outbox_select_admin` | política RLS (`SELECT`, `authenticated`, `has_role('admin')`) | leitura |
| `private.central_outbox_sla()` | função de trigger, `SECURITY DEFINER` | trigger em `sla_notifications` |
| trigger `central_outbox_sla` | `AFTER INSERT OR UPDATE`, por linha | `public.sla_notifications` |
| `private.central_eventos_conferir()` | função, `SECURITY DEFINER` | chamada por `publicar` |
| `private.central_eventos_publicar()` | função, `SECURITY DEFINER`, `EXECUTE` só para `postgres` | job `pg_cron` |
| job `central-eventos-publicar` | `pg_cron`, `* * * * *` | a cada minuto |

### Colunas de `central_eventos_outbox` 🟢

| Coluna | Tipo | Observação |
|--------|------|-----------|
| `id` | `bigint identity` | chave; define a ordem de envio |
| `tipo` | `text` | hoje só `requisicao.sla_vencida` |
| `idempotency_key` | `text unique` | `sla:<req>:<etapa normalizada>:<epoch>` |
| `ocorrido_em` | `timestamptz` | `last_notified_at` do aviso |
| `entidade_tipo`, `entidade_id`, `entidade_numero` | `text` | `requisicao`, uuid, ticket |
| `payload` | `jsonb` | `ticket`, `titulo`, `etapa`, `requisitante_email`, `envio_legado` |
| `corpo` | `text` | JSON final, fixado na 1ª tentativa |
| `status` | `text` com `check` | `pendente`, `enviando`, `enviado`, `falha` |
| `tentativas` | `int` | 0 a 8 |
| `proxima_tentativa_em` | `timestamptz` | quando pode tentar de novo |
| `request_id` | `bigint` | id da chamada no `pg_net` |
| `ultimo_erro` | `text` | até 500 caracteres |
| `criado_em`, `enviado_em` | `timestamptz` | |

### Contrato de saída (para a Central) 🟢

| Item | Valor |
|------|-------|
| Método e URL | `POST` no segredo `central_eventos_url`, ou padrão fixo `https://ubdkoqxfwcraftesgmbw.supabase.co/functions/v1/eventos-ingest` |
| Cabeçalhos | `Content-Type: application/json`, `x-origem: vprequisicoes`, `x-timestamp` (epoch s), `x-assinatura: sha256=<hex>` |
| Assinatura | HMAC-SHA256 de `"<x-timestamp>.<corpo>"` com o segredo `central_eventos_segredo` |
| Corpo | `{tipo, idempotency_key, ocorrido_em (UTC, "…Z"), entidade {tipo, id, numero}, payload}` |
| Timeout | 15 000 ms |
| Respostas tratadas | 2xx entregue; 400/401/403/404/413 definitivo; demais, nova tentativa |

### Configuração (Vault) 🟢

| Segredo | Obrigatório | Efeito se ausente |
|---------|-------------|-------------------|
| `central_eventos_segredo` | sim | `publicar` retorna sem fazer nada |
| `central_eventos_url` | não | usa a URL padrão fixa |

Dependências de extensão: `pg_cron`, `pg_net` (`net.http_post`, `net._http_response`), `vault` e `pgcrypto` (`extensions.hmac`). 🟢

## Fluxo Principal

1. O job de SLA (035, a cada 4 h) envia o WhatsApp, registra em `whatsapp_notification_log` e grava `sla_notifications` (`INSERT … ON CONFLICT DO UPDATE`). 🟢
2. O trigger `central_outbox_sla` lê ticket, título e e-mail do requisitante (`requisitions` + `profiles`) e o último `status` de `REQUISITANTE_SLA_VENCIDO` no log; monta a chave de idempotência e insere o evento `pendente` com `ON CONFLICT DO NOTHING`. 🟢
3. A cada minuto, `publicar` lê o segredo e a URL do Vault; sem segredo, termina. 🟢
4. `publicar` chama `conferir`, que olha até 200 linhas `enviando` e as encerra ou devolve para `pendente`. 🟢
5. `publicar` seleciona até 50 `pendente` vencidos (`FOR UPDATE SKIP LOCKED`, por `id`). 🟢
6. Para cada um: monta e **fixa** o corpo, gera o carimbo e a assinatura, chama `net.http_post` (assíncrono) e grava `status = enviando`, `request_id`, `tentativas + 1`. 🟢
7. No minuto seguinte, `conferir` lê `net._http_response` e decide: 2xx entregue; definitivo em falha; outros com espera de `tentativas²` minutos ou falha após 8. 🟢
8. Ao final de cada execução, apaga `enviado` com mais de 30 dias. 🟢

### Máquina de estados 🟢

```
            trigger
               │
               ▼
          ┌─────────┐  publicar (envia)   ┌──────────┐
          │pendente │ ──────────────────► │ enviando │
          └─────────┘ ◄────────────────── └──────────┘
               ▲   conferir: erro temporário / sem resposta 10 min
               │                              │  │
               │                    2xx       │  │ 400/401/403/404/413
               │                              ▼  ▼ ou 8ª tentativa
               │                        ┌─────────┐  ┌───────┐
               └────────────────────────│ enviado │  │ falha │ (terminal)
                                        └─────────┘  └───────┘
                                       (apagado em 30 dias)
```

## Fluxos Alternativos

- **Sem segredo no Vault:** `publicar` retorna; eventos acumulam como `pendente`; nada é conferido nem apagado. 🟢
- **Erro dentro do trigger** (consulta, inserção, chave): vira `WARNING`; o aviso de SLA segue; o evento não existe. 🟢
- **Requisição ou perfil inexistente:** `req` nulo; o evento sai sem ticket, título e e-mail (campos nulos removidos). 🟢
- **Mesmo aviso repetido:** a chave coincide; `ON CONFLICT DO NOTHING`; nada novo. 🟢
- **Central responde 5xx, 429, 408 ou erro de rede:** nova tentativa com espera 1, 4, 9, 16, 25, 36, 49 min; na 8ª, `falha`. 🟢
- **Rejeição 400/401/403/404/413:** `falha` imediata, com o corpo da resposta no erro. 🟢
- **Resposta do `pg_net` ausente:** espera 10 min parado em `enviando`, depois reenvia ou falha na 8ª. 🟢
- **Reenvio de evento já recebido:** a Central deve descartar pela chave (🟡 comportamento da Central não verificado). 🟡
- **Duas execuções simultâneas do job:** `SKIP LOCKED` evita pegar a mesma linha; `conferir` não tem trava e pode atualizar a mesma linha duas vezes (efeito inofensivo). 🟡
- **Código HTTP 3xx/2xx fora da faixa 200–299:** cai no ramo de nova tentativa. 🟢

## Dependências

- **Banco:** `sla_notifications` (origem), `requisitions`, `profiles`, `whatsapp_notification_log`, `private.has_role` (`002`). 🟢
- **Extensões:** `pg_cron`, `pg_net`, `vault`, `pgcrypto`. 🟢
- **Externo:** API `eventos-ingest` da Central de Eventos (outro projeto Supabase). 🟢
- **Operacional:** segredo HMAC cadastrado nos dois lados (`central_eventos_segredo` aqui; `eventos_hmac_vprequisicoes` na Central). 🟢
- **Aplicação (TypeScript):** nenhuma dependência nem consumidor. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Padrão outbox no banco, com trigger na tabela já existente de avisos | `:61-121` | 🟢 |
| Modo sombra: publica sem alterar o envio atual | `:1-7` | 🟢 |
| Captura nunca falha o job de origem (`exception when others` → `WARNING`) | `:73-112` | 🟢 |
| Idempotência por chave determinística com `UNIQUE` | `:29`, `:93-95`, `:108` | 🟢 |
| Chave só com `[a-z0-9]` porque a Central rejeita acentos | `:92-94` | 🟢 |
| Corpo fixado na primeira tentativa e reutilizado | `:224-233` | 🟢 |
| Assinatura HMAC com carimbo de tempo, novo a cada tentativa | `:235-236` | 🟢 |
| Envio assíncrono por `pg_net` e conferência em passo separado | `:125-184`, `:238-248` | 🟢 |
| Espera quadrática, máximo de 8 tentativas | `:175` | 🟢 |
| Códigos definitivos fixos (400/401/403/404/413) | `:163` | 🟢 |
| `FOR UPDATE SKIP LOCKED` e lote de 50 | `:219-222` | 🟢 |
| Segredo no Vault; migração aplicável antes do segredo | `:19-22`, `:205-209` | 🟢 |
| Visibilidade somente para admin; escrita só por funções `SECURITY DEFINER` | `:49-59` | 🟢 |
| Telefone fora do evento por privacidade | `:24` | 🟢 |
| Faxina em 30 dias só para entregues | `:257-259` | 🟢 |
| URL padrão fixa no código | `:213` | 🟢 |
| Agendamento a cada minuto, com o nome do job fixo | `:266-270` | 🟢 |

## Estado Interno

- **Tabela `central_eventos_outbox`:** única fonte de estado; `status`, `tentativas`, `proxima_tentativa_em`, `request_id`, `corpo`. 🟢
- **`net._http_response`** (do `pg_net`): guarda as respostas, com retenção não controlada por esta unit. 🟡
- **Vault:** segredos de assinatura e URL. 🟢
- **Nenhum estado de aplicação nem de tela.** 🟢

## Observabilidade

- Estado e último erro por evento na tabela, legíveis só para admin (RLS). 🟢
- `WARNING` do Postgres para falha de captura (`central_outbox_sla: <msg> (<sqlstate>)`). 🟢
- Sem alerta para `falha`, fila parada ou ausência de segredo; sem métrica de atraso; sem tela. 🟢
- Sem registro de quantos eventos a Central aceitou como duplicados. 🟡
- Para o modo sombra, o campo `envio_legado` permite cruzar com o WhatsApp, mas **não há consulta nem relatório versionados**. 🟢

## Riscos e Lacunas

- 🔴 Captura perdida em silêncio (`WARNING` apenas) distorce a comparação do modo sombra.
- 🔴 Falhas definitivas e fila acumulada sem alerta; um segredo errado (401) só aparece na tabela.
- 🔴 Existência do segredo e dos eventos em produção não verificável pelo repositório.
- 🟡 `envio_legado` lê o último registro da requisição, não o do aviso exato; depende da ordem de gravação do job.
- 🟡 `x-timestamp` novo a cada tentativa, mas o corpo é fixo: a Central precisa tolerar reenvio com carimbos diferentes e janela de tempo.
- 🟡 Conferência e faxina só rodam com segredo cadastrado; remoção posterior do segredo deixa `enviando` sem conferência.
- 🟡 Retenção de `net._http_response` desconhecida: resposta expurgada gera reenvio desnecessário.
- 🟡 `conferir` sem trava própria; `cron.schedule` com nome fixo, sem remoção ao desligar.
- 🟡 Dado pessoal (e-mail e título livre) enviado a outro sistema.
- 🔴 Contrato da Central (`eventos-ingest`) e validação de chave/duplicado fora do repositório; unit `partial`; sem teste versionado.
