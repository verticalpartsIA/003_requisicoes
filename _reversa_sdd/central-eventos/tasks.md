# central-eventos, Tarefas de Implementação

> Sequência executável para reimplementar a unit Central de Eventos (caixa de saída em modo sombra para o aviso de SLA) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Projeto Supabase do VPRequisições com as extensões `pg_cron`, `pg_net`, `vault` e `pgcrypto` (`extensions.hmac`) habilitadas. 🟢
- [ ] Schema `private` e função `private.has_role(app_role)` (migração 002). 🟢
- [ ] Migração 035 aplicada: `sla_notifications` e o job `sla-breach-check-4h`; migração 028: `whatsapp_notification_log` com `created_at`. 🟢
- [ ] Acesso à Central de Eventos (`vpsistema.com/eventos`) e à função `eventos-ingest`, com o segredo cadastrado lá como `eventos_hmac_vprequisicoes` (**fora do repositório**). 🔴
- [ ] Contrato do corpo aceito pela Central: campos, formato da chave de idempotência (só `[a-z0-9]`, `:` e `-`?), janela de tolerância do `x-timestamp`, resposta a duplicados. 🔴
- [ ] Permissão para cadastrar segredos no Vault (`vault.create_secret`) no SQL editor. 🟢

## Tarefas

### Tabela e acesso

- [ ] T-01, Criar `central_eventos_outbox` com as colunas, a restrição `status in ('pendente','enviando','enviado','falha')`, a chave única de idempotência e o índice `(status, proxima_tentativa_em)`.
  - Origem no legado: `database/037_central_eventos_outbox.sql:26-47`
  - Critério de pronto: inserir duas linhas com a mesma `idempotency_key` falha; status fora da lista é rejeitado.
  - Confiança: 🟢

- [ ] T-02, Ligar RLS com uma política: `SELECT` para `authenticated` somente com `private.has_role('admin')`; sem permissão de escrita para o papel `authenticated`.
  - Origem: `037:49-59`
  - Critério de pronto: admin lista as linhas; outro papel recebe lista vazia; `INSERT` direto por `authenticated` é negado.
  - Confiança: 🟢

### Captura

- [ ] T-03, Função de trigger `private.central_outbox_sla()` (`SECURITY DEFINER`, `search_path = public, private`): ler ticket, título e e-mail do requisitante; ler o último `status` do WhatsApp para `REQUISITANTE_SLA_VENCIDO`; inserir o evento `requisicao.sla_vencida` com `ON CONFLICT DO NOTHING`; todo erro vira `WARNING` e o trigger devolve `new`.
  - Origem: `037:63-114`
  - Critério de pronto: gravar `sla_notifications` cria uma linha `pendente`; forçar um erro na leitura não impede a gravação de origem.
  - Confiança: 🟢

- [ ] T-04, Chave de idempotência `sla:<requisition_id>:<etapa normalizada>:<epoch de last_notified_at>` (minúscula, sem acentos por `translate`, só `[a-z0-9]`); `payload` sem nulos com `ticket`, `titulo`, `etapa`, `requisitante_email`, `envio_legado`; **sem telefone**.
  - Origem: `037:88-107`, `:24`
  - Critério de pronto: etapa "COTAÇÃO" gera `...:cotacao:...`; o payload nunca contém telefone.
  - Confiança: 🟢

- [ ] T-05, Criar o trigger `central_outbox_sla` em `sla_notifications` (`AFTER INSERT OR UPDATE`, por linha) e `REVOKE ALL` da função para `PUBLIC`.
  - Origem: `037:116-121`
  - Critério de pronto: reaplicar a migração não duplica o trigger.
  - Confiança: 🟢

### Publicação e conferência

- [ ] T-06, `private.central_eventos_conferir()`: para até 200 linhas `enviando`, ler `net._http_response`; 2xx → `enviado`; 400/401/403/404/413 → `falha`; demais → `pendente` com espera `tentativas²` minutos, ou `falha` na 8ª tentativa; sem resposta, só agir após 10 min.
  - Origem: `037:125-186`
  - Critério de pronto: cada resposta simulada leva ao estado e à espera esperados (ver TT-04 a TT-06).
  - Confiança: 🟢

- [ ] T-07, `private.central_eventos_publicar()`: ler o segredo e a URL do Vault (sair sem segredo); chamar a conferência; selecionar até 50 `pendente` vencidos com `FOR UPDATE SKIP LOCKED`; fixar o `corpo` na 1ª tentativa; assinar com HMAC-SHA256 de `"<timestamp>.<corpo>"`; enviar por `net.http_post` (timeout 15 s); marcar `enviando`, `request_id`, `tentativas + 1`; apagar `enviado` com mais de 30 dias.
  - Origem: `037:190-264`
  - Critério de pronto: sem segredo nada é enviado; com segredo, o cabeçalho `x-assinatura` é validado pela Central.
  - Confiança: 🟢 · **ver T-17 (URL padrão fixa).**

- [ ] T-08, Agendar `central-eventos-publicar` a cada minuto no `pg_cron`; permitir `EXECUTE` só ao `postgres`.
  - Origem: `037:263-270`
  - Critério de pronto: o job aparece em `cron.job` e roda a cada minuto; reaplicar a migração não duplica o job.
  - Confiança: 🟢 · **ver T-16 (idempotência do agendamento).**

### Operação

- [ ] T-09, Roteiro de ativação: cadastrar `central_eventos_segredo` (e, se preciso, `central_eventos_url`) no Vault e cadastrar o mesmo valor na Central.
  - Origem: `037:19-22`
  - Critério de pronto: um aviso de SLA de teste chega à Central e a linha vira `enviado`.
  - Confiança: 🟢

- [ ] T-10, Registrar a entrada no `CHANGELOG.md` conforme a convenção do repositório.
  - Origem: `CLAUDE.md` (regra de documentação); `CHANGELOG.md:21`
  - Critério de pronto: linha no topo do changelog.
  - Confiança: 🟢

## Testes

O legado **não tem teste versionado** (🟢); só um teste manual relatado em branch descartável (🟡, `CHANGELOG.md:21`). Em banco, usar `pgTAP` ou script SQL em branch descartável, com `net.http_post` e `net._http_response` simulados.

- [ ] TT-01, Captura: aviso novo cria evento; atualização com o mesmo instante não duplica; etapa com acento gera chave normalizada. 🟢
- [ ] TT-02, Captura: erro forçado no trigger não impede a gravação em `sla_notifications` e gera `WARNING`. 🟢
- [ ] TT-03, Privacidade: o payload não contém telefone; só os campos esperados. 🟢
- [ ] TT-04, Conferência: 200 → `enviado` com `enviado_em`; 401 → `falha` com o texto do erro. 🟢
- [ ] TT-05, Conferência: 503 volta a `pendente` com espera de 1, 4, 9… min; na 8ª tentativa vira `falha`. 🟢
- [ ] TT-06, Conferência: sem resposta há menos de 10 min não muda; com mais de 10 min repete; com 8 tentativas falha. 🟢
- [ ] TT-07, Publicação: sem segredo não envia; com segredo assina corretamente (comparar o HMAC com um valor calculado fora do banco); corpo fixado e igual na 2ª tentativa. 🟢
- [ ] TT-08, RLS: admin lê, outro papel não lê, `authenticated` não escreve. 🟢
- [ ] TT-09, Concorrência: duas execuções simultâneas de `publicar` não enviam a mesma linha duas vezes. 🟡
- [ ] TT-10, Faxina: `enviado` com mais de 30 dias é apagado; `falha` e `pendente` ficam. 🟢

## Correções e melhorias do legado

- [ ] T-11 **(correção)**, **Não perder captura em silêncio**: registrar a falha do trigger em uma tabela de erros (ou em linha `falha` na própria caixa de saída) e criar uma rotina de reconciliação que compare `sla_notifications` com a caixa de saída e recrie os eventos que faltam.
  - Origem: RN-02; lacuna 1
  - Critério de pronto: um erro forçado na captura deixa rastro e a reconciliação recupera o evento.
  - Confiança: 🟡 · **prioritária**: sem isso a comparação do modo sombra não é confiável.

- [ ] T-12 **(correção)**, **Alerta de fila parada e de falha**: expor contagens por status, idade do evento pendente mais antigo e falhas das últimas 24 h (consulta ou visão para o admin) e avisar quando houver `falha` ou atraso acima de um limite.
  - Origem: lacuna 2; `design.md` (Observabilidade)
  - Critério de pronto: um `401` por segredo errado gera alerta em até alguns minutos.
  - Confiança: 🟡 · **prioritária**.

- [ ] T-13 **(melhoria)**, **Consulta de comparação do modo sombra**: visão que cruze `envio_legado` com o estado de entrega e com o resultado da simulação na Central, para os 7 dias úteis de avaliação.
  - Origem: lacuna 6; `CHANGELOG.md:21`
  - Critério de pronto: relatório diário de divergências entre WhatsApp e Central.
  - Confiança: 🟡 · depende de ler o resultado da simulação na Central (🔴).

- [ ] T-14 **(correção)**, **Conferência e faxina independentes do segredo**: separar o job de conferência e de limpeza do de envio, para que remover o segredo não deixe linhas em `enviando` nem pare a faxina.
  - Origem: lacuna 7; `037:205-215`
  - Critério de pronto: sem segredo, as linhas `enviando` ainda são encerradas e a faxina roda.
  - Confiança: 🟡

- [ ] T-15 **(melhoria)**, **Reenvio por conta de resposta expurgada**: ler a política de retenção de `net._http_response`, ajustar o prazo de espera de 10 min a ela e garantir que a Central trate o reenvio como duplicado sem efeito.
  - Origem: lacuna 8; RN-18
  - Critério de pronto: resposta expurgada não gera efeito duplicado na Central.
  - Confiança: 🔴 · depende da Central.

- [ ] T-16 **(correção)**, **Agendamento idempotente e desligável**: usar `cron.unschedule` condicional antes de `cron.schedule`; fornecer script de desligamento (remover trigger, job e, opcionalmente, a tabela).
  - Origem: lacuna 10; `037:266-270`
  - Critério de pronto: reaplicar não duplica o job; há roteiro de reversão.
  - Confiança: 🟡

- [ ] T-17 **(correção)**, **Remover a URL padrão fixa do código:** exigir `central_eventos_url` no Vault (ou tabela de configuração) e tratar a ausência como "desligado" com aviso.
  - Origem: lacuna 4; `037:213`
  - Critério de pronto: nenhuma URL de projeto Supabase no SQL versionado.
  - Confiança: 🟢

- [ ] T-18 **(melhoria)**, **Generalizar para outros eventos de negócio**: transformar o trigger de SLA em um padrão reutilizável (função de publicação por tipo) para publicar criação, aprovação, compra e recebimento, a partir de `audit_logs`.
  - Origem: lacuna 5
  - Critério de pronto: um segundo tipo de evento publicado sem alterar a fila.
  - Confiança: 🔴 · depende da decisão sobre o futuro da Central e do WhatsApp.

- [ ] T-19 **(melhoria)**, **Privacidade:** definir com a Central a retenção do e-mail e do título livre e avaliar mascarar ou enviar apenas identificadores.
  - Origem: RN-23; lacuna 9
  - Critério de pronto: decisão registrada; payload ajustado se necessário.
  - Confiança: 🔴 · decisão de negócio/jurídica.

- [ ] T-20 **(melhoria)**, **Tolerância ao carimbo de tempo:** documentar e testar o comportamento do `x-timestamp` novo a cada tentativa com o corpo fixo, e a janela aceita pela Central.
  - Origem: `design.md` (Riscos)
  - Critério de pronto: reenvio após 40 min é aceito pela Central.
  - Confiança: 🔴 · depende da Central.

## Ordem sugerida

1. T-01 e T-02 (tabela e acesso), depois T-03 a T-05 (captura).
2. T-06 e T-07, depois T-08; T-09 e T-10 na ativação.
3. Testes TT-01 a TT-10 junto de cada bloco, em branch descartável.
4. Correções: **T-11 primeiro** (captura confiável), depois **T-12** (alerta); T-14, T-16 e T-17 em seguida.
5. T-13 durante o modo sombra; T-15, T-19 e T-20 quando a Central confirmar o contrato.
6. T-18 só depois de decidir o destino da Central.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Critério e prazo para trocar o WhatsApp do SLA pela Central, ou desligar a sombra | T-13, T-18 | Produto |
| Contrato do `eventos-ingest` (chave, janela do carimbo, duplicados) | T-15, T-20 | Quem administra a Central |
| Retenção e mascaramento de e-mail e título | T-19 | Negócio / jurídico |
| Local do alerta (e-mail, WhatsApp, Central) | T-12 | Operação |
| Outros eventos a publicar além do SLA | T-18 | Produto |

## Lacunas Pendentes (🔴)

- Contrato real da Central (`eventos-ingest`): campos obrigatórios, janela do carimbo e tratamento de duplicados. Bloqueiam T-15 e T-20.
- Estado em produção: segredo cadastrado? eventos entregues? quantos em `falha`? Afeta a prioridade de T-11 e T-12.
- Resultado da simulação na Central (como ler) para comparar com o WhatsApp. Bloqueia T-13.
- Retenção real de `net._http_response`. Afeta T-15.
- Relação com o WhatsApp do SLA e com o espelho do VP Click para decidir o destino da integração (ver `whatsapp-sla-links-rapidos` e `vpclick` T-22).
