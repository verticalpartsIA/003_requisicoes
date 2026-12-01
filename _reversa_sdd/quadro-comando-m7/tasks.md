# quadro-comando-m7, Tarefas de Implementação

> Sequência executável para reimplementar a unit M7 (Quadro de Comando) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Função `set_updated_at()` (migração `001`) e extensão `pgcrypto`
- [ ] Sessão do app e `useAuth` (`user.id`); rota pública liberada em `__root.tsx` para `/pedido-comando/`
- [ ] `supabaseBrowser`, `supabaseRest` e `getSupabaseEnv` (`VITE_SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`)
- [ ] Variáveis do gateway de WhatsApp: `EVOLUTION_URL`, `EVOLUTION_APIKEY`, `EVOLUTION_INSTANCE`
- [ ] `renderHtmlToPdfBlob` (unit `pdf`)
- [ ] Componentes de UI: `Dialog`, `Table`, `Card`, `Progress`, `Input`, `Textarea`, `Label`, `Button`
- [ ] `FIELD_ERROR_CLASS`, `friendlySupabaseError`, `date-fns` com `ptBR`, `zod`, `sonner`

## Tarefas

### Banco e Storage

- [ ] T-01, Criar o enum `comando_pedido_status` (`rascunho`, `enviado`, `visualizado`, `respondido`), a sequência `comando_pedidos_numero_seq` e as funções `gerar_token_comando()` (24 bytes em hex) e `gerar_numero_documento_comando()` (`QC-AAAA-NNNN`)
  - Origem no legado: `database/015_comando_quadro_pedidos.sql`
  - Critério de pronto: dois pedidos criados no mesmo ano têm números e tokens distintos
  - Confiança: 🟢

- [ ] T-02, Criar as tabelas `comando_pedidos`, `comando_anexos` e `comando_auditoria` (campos do `design.md`), os índices em `status`, `token` e `pedido_id`, e o trigger `set_updated_at`
  - Origem no legado: `015.sql`
  - Critério de pronto: `numero_documento` e `token` únicos; anexos e auditoria apagados em cascata com o pedido
  - Confiança: 🟢

- [ ] T-03, Ligar RLS nas três tabelas com política `for all to authenticated using (true)`
  - Origem no legado: `015.sql`
  - Critério de pronto: usuário autenticado lê e escreve; `anon` não acessa nenhuma
  - Confiança: 🟢 (para reproduzir) / 🔴 (ver T-29)

- [ ] T-04, Criar o bucket privado `comando-anexos` (10 MB; `image/jpeg`, `image/png`, `image/webp`, `application/pdf`) e a política de leitura para `authenticated`; sem política de escrita
  - Origem no legado: `015.sql` (final)
  - Critério de pronto: leitura por URL assinada funciona para o painel; escrita só pelo service role
  - Confiança: 🟢 (no repositório) / 🔴 (estado em produção; ver TM-01)

### Tipos e utilitários

- [ ] T-05, Definir tipos e constantes: `ComandoPedido`, `ComandoAnexo`, `ComandoAuditoria`, `COMANDO_SECOES` (8), `COMANDO_STATUS_LABELS`, `COMANDO_LINK_EXPIRATION_DAYS = 7`, `JsonValue`
  - Origem no legado: `src/features/comando/types.ts`
  - Critério de pronto: `approvals` e `purchases` continuam importando `JsonValue` (ou ganham o tipo em módulo comum; ver T-30)
  - Confiança: 🟢

- [ ] T-06, `humanizeKey` e `humanizeValue`
  - Origem no legado: `src/features/comando/format.ts`
  - Critério de pronto: booleano vira "Sim/Não"; lista vira texto com vírgulas; vazio vira `null`; objeto vira JSON compacto
  - Confiança: 🟢

### Painel interno (`/comando`)

- [ ] T-07, Criar a rota `/comando` com título "M7 Quadro de Comando — VPRequisições" e o item de sidebar "M7 - Quadro Comando"
  - Origem no legado: `src/routes/comando.tsx:63-71`, `app-sidebar.tsx:47`
  - Critério de pronto: rota abre só com sessão
  - Confiança: 🟢

- [ ] T-08, Client do painel: `listComandoPedidos`, `getComandoPedidoDetalhe`, `createComandoPedido` (status `rascunho`; e-mail, projeto e observações `null` se vazios), `marcarComandoPedidoEnviado`, `reabrirComandoPedido`, `excluirComandoPedido`
  - Origem no legado: `src/features/comando/client.ts:11-126`
  - Critério de pronto: cada função faz o `UPDATE`/`INSERT` descrito no `design.md`
  - Confiança: 🟢

- [ ] T-09, Lista com filtros por status (Todos, Rascunho, Enviado, Visualizado, Respondido) e contadores, tabela com número, cliente, telefone, status, criado em e expira em; vazio mostra "Nenhum pedido encontrado."
  - Origem no legado: `comando.tsx:73-96`, `:177-208`, `:419-512`
  - Critério de pronto: RN-39; clicar na linha abre o detalhe
  - Confiança: 🟢

- [ ] T-10, Diálogo "Novo Pedido": nome e telefone obrigatórios (mensagens "Informe o nome do cliente." / "Informe o telefone do cliente."), e-mail, projeto e observações internas opcionais; após criar, recarregar e abrir o detalhe
  - Origem no legado: `comando.tsx:249-279`, render em `:514-579`
  - Critério de pronto: RN-02
  - Confiança: 🟢

- [ ] T-11, Diálogo de detalhe: dados do cliente, ações, histórico (linha do tempo da auditoria), respostas por seção de `COMANDO_SECOES` e anexos por seção com link assinado de 3600 s
  - Origem no legado: `comando.tsx:115-151`, `:219-247`, `:581-755`
  - Critério de pronto: RN-40; seção sem valores não aparece
  - Confiança: 🟢

- [ ] T-12, Ações do detalhe: "Copiar link", "Abrir formulário público", "Enviar/Reenviar via WhatsApp", e (só `respondido`) "Baixar PDF" e "Reabrir para o cliente"
  - Origem no legado: `comando.tsx:281-371`, `:639-678`
  - Critério de pronto: "Copiar link" não muda o status; "Enviar" em `rascunho` marca `enviado` antes de mandar
  - Confiança: 🟢

- [ ] T-13, Envio de WhatsApp com queda para `wa.me`: texto da mensagem com número do documento, link e "válido por 7 dias"; normalização do telefone (só dígitos; até 11 dígitos recebe `55`)
  - Origem no legado: `comando.tsx:292-328`, `client.ts:128-146`, `api.ts:63-64`
  - Critério de pronto: RN-33 a RN-35; gateway fora do ar abre o `wa.me`
  - Confiança: 🟢

- [ ] T-14, **Marcar `enviado` só depois de a mensagem sair, ou avisar quando só o `wa.me` foi aberto** (correção)
  - Origem no legado: `comando.tsx:297-322` (RN-36)
  - Critério de pronto: pedido não fica `enviado` sem mensagem enviada, ou a tela diz que o envio é manual
  - Confiança: 🟡 (depende de decisão)

- [ ] T-15, **Renovar o prazo ao reenviar** e destacar pedidos vencidos na lista (correção)
  - Origem no legado: `comando.tsx:297-322`, `:504-506` (RN-05; Lacuna 9)
  - Critério de pronto: reenviar um link vencido o torna válido de novo; a lista mostra "Vencido"
  - Confiança: 🟡 (depende de decisão)

### Server functions públicas

- [ ] T-16, `getPedidoPublico`: buscar por token (mínimo 10 caracteres); recusar não encontrado, `rascunho` e expirado; se `enviado`, `PATCH` para `visualizado` com `visualizado_at` e auditoria `visualizado` (IP e user-agent); devolver pedido e anexos por criação
  - Origem no legado: `api.ts:83-110`, `:14-41`
  - Critério de pronto: RN-03, RN-06, RN-07 com as mesmas mensagens
  - Confiança: 🟢

- [ ] T-17, `enviarRespostasPublico`: recusar não encontrado, `rascunho`, expirado e `respondido`; `PATCH` com `respostas`, `status='respondido'` e `respondido_at`; auditoria `respondido`
  - Origem no legado: `api.ts:114-146`
  - Critério de pronto: RN-08
  - Confiança: 🟢

- [ ] T-18, `uploadAnexoPublico`: recusar não encontrado, expirado e `respondido`; limite de 10 MB; caminho `<token>/<timestamp>_<nome sanitizado>` no bucket; `INSERT` em `comando_anexos` com `file_name` original, tamanho e tipo
  - Origem no legado: `api.ts:150-212`
  - Critério de pronto: RN-27, RN-28, RN-30
  - Confiança: 🟢

- [ ] T-19, `removerAnexoPublico`: recusar não encontrado e `respondido`; apagar o arquivo e a linha; anexo inexistente ou de outro pedido devolve `ok: true`
  - Origem no legado: `api.ts:214-244`
  - Critério de pronto: RN-31
  - Confiança: 🟢

- [ ] T-20, **Validar no servidor** (correção): esquema das respostas por seção (campos conhecidos, tamanhos máximos, obrigatórios), tipo de arquivo no upload, expiração e `rascunho` em `uploadAnexoPublico` e `removerAnexoPublico`, e conferir o `DELETE` do Storage
  - Origem no legado: `api.ts:116-119`, `:163-169`, `:214-241` (RN-09, RN-30 a RN-32)
  - Critério de pronto: JSON arbitrário ou arquivo de tipo não permitido é recusado com mensagem clara; remoção após o prazo é recusada
  - Confiança: 🟡 (depende de decisão; Lacunas 4 e 11)

- [ ] T-21, **Exigir sessão e restringir destinatário em `enviarWhatsAppComando`** (correção de segurança): só usuário autenticado; telefone deve ser o do pedido; texto montado no servidor a partir do pedido; remover URL, chave e instância padrão do código e falhar quando faltarem as variáveis
  - Origem no legado: `api.ts:47-79`, `comando.tsx:309-315` (Lacuna 1)
  - Critério de pronto: chamada sem sessão é recusada; texto livre e número arbitrário não são aceitos; sem variáveis de ambiente, o envio falha com erro claro
  - Confiança: 🟡 (correção proposta; a chave `<chave padrão fixa no código>` precisa de rotação, ver TM-04)

- [ ] T-22, **Escapar o HTML do PDF e isolar o iframe** (correção de segurança): função de escape para todo valor de `respostas`, `file_name` e dados do cliente em `buildComandoPdfHtml`; `iframe` com `sandbox` (sem `allow-scripts`, com `allow-same-origin` só se o `html2canvas` precisar)
  - Origem no legado: `pdf-template.ts:40-111`, `pdf/client.ts:114-126`
  - Critério de pronto: valor `<img src=x onerror=...>` aparece como texto no PDF e não executa
  - Confiança: 🟡 (correção proposta; execução original não reproduzida; o iframe vive na unit `pdf`)

### Formulário público (`/pedido-comando/$token`)

- [ ] T-23, Criar a rota pública com `robots noindex,nofollow`, o `PublicShell` (logo e rodapé) e os cinco estados da página (`loading`, `error`, `form`, `already`, `success`)
  - Origem no legado: `pedido-comando.$token.tsx:45-56`, `:524-535`, `:722-787`, `:1564-1582`; `__root.tsx:162-177`
  - Critério de pronto: sem sidebar; erro do servidor aparece na tela; `respondido` mostra "Formulário já respondido"
  - Confiança: 🟢

- [ ] T-24, Estado das 8 seções com os padrões (`qtdProduto = "1"`, `dataSolicitacao` = hoje) e `mergeSection` ao carregar respostas salvas
  - Origem no legado: `pedido-comando.$token.tsx:48-256`, `:545-572`
  - Critério de pronto: RN-24; reabrir mostra as respostas anteriores
  - Confiança: 🟢

- [ ] T-25, Catálogo de opções do formulário (motor, freio, encoder, PPR, botoeira, modelos, portas) como constantes, de preferência em módulo próprio
  - Origem no legado: `pedido-comando.$token.tsx:258-330`
  - Critério de pronto: valores e rótulos idênticos aos do `design.md`; mudar um modelo não exige tocar na tela
  - Confiança: 🟢 (valores) / 🟡 (módulo próprio é melhoria)

- [ ] T-26, Navegação de 8 etapas com barra de progresso, botão "Próximo", "Voltar" e botões de etapa que só voltam; rolagem ao topo a cada troca
  - Origem no legado: `pedido-comando.$token.tsx:332-341`, `:679-693`, `:789-840`
  - Critério de pronto: RN-15
  - Confiança: 🟢

- [ ] T-27, `validateStep` das etapas 1 a 6 com as mensagens do legado (comerciais, motor, encoder, botoeira, porta de cabina, porta de pavimento); Distâncias e Observações sem validação
  - Origem no legado: `pedido-comando.$token.tsx:625-677`
  - Critério de pronto: RN-16 a RN-21; mensagens idênticas, uma por vez, via `toast.error`
  - Confiança: 🟢

- [ ] T-28, Efeitos de cálculo: `caboManobra` = soma de cinco distâncias + 10000; paradas da botoeira de cabina = `qtdParadas` limitado a 10 (vidro) ou 21 (inox); uma linha de distância por parada ("Base (nível do poço)" e "Em relação ao Nº andar")
  - Origem no legado: `pedido-comando.$token.tsx:574-623`
  - Critério de pronto: RN-22 e RN-23; cenários "Cabo de manobra" e "Paradas da botoeira"
  - Confiança: 🟢

- [ ] T-29, `FileUploadField` e os cinco campos de anexo (`motor_plaqueta1`, `motor_plaqueta2`, `encoder_foto1`, `encoder_foto2`, `botoeira_logo`): recusar acima de 10 MB, enviar em base64, prévia de imagem, listar e remover
  - Origem no legado: `pedido-comando.$token.tsx:245-255`, `:410-520`, `:966-1100`
  - Critério de pronto: RN-27; anexo aparece, pode ser removido e não volta após remover
  - Confiança: 🟢

- [ ] T-30, `handleSubmit`: enviar as 8 seções ao servidor e mostrar "Recebemos suas respostas!"; falha vira `toast.error`
  - Origem no legado: `pedido-comando.$token.tsx:695-720`, `:770-787`
  - Critério de pronto: RN-08; cenário "Enviar respostas"
  - Confiança: 🟢

- [ ] T-31, **Revalidar todas as etapas no envio** (melhoria) e **não enviar campos de blocos respondidos "não"** (limpar encoder, porta de cabina e porta de pavimento quando "possui" for "não")
  - Origem no legado: `pedido-comando.$token.tsx:695-698`, `:702-711` (RN-26)
  - Critério de pronto: voltar e esvaziar um obrigatório impede o envio; `respostas` não guarda dados de um bloco desligado
  - Confiança: 🟡 (depende de decisão)

- [ ] T-32, **Guardar rascunho do cliente** (melhoria): salvar as respostas parciais a cada etapa (no navegador ou no servidor) e restaurar ao reabrir o link
  - Origem no legado: ausência (RN-25; Lacuna 6)
  - Critério de pronto: fechar a página e voltar pelo link restaura etapa e campos
  - Confiança: 🟡 (depende de decisão; se for no servidor, entra em T-20)

- [ ] T-33, Liberar `URL.createObjectURL` das prévias de anexo
  - Origem no legado: `pedido-comando.$token.tsx:439` (sem `revokeObjectURL`)
  - Critério de pronto: trocar de arquivo ou sair da etapa não acumula `ObjectURL`
  - Confiança: 🟡 (melhoria)

### PDF e apresentação

- [ ] T-34, `generateComandoPdf`: URLs assinadas de 300 s para anexos de imagem; `buildComandoPdfHtml` com cabeçalho do cliente, seções preenchidas, `andares` como "Distância — Pavimento N … mm", anexos com rótulos (`ANEXO_LABELS`), rodapé "Documento confidencial"; download de `<número>-quadro-comando.pdf`
  - Origem no legado: `pdf.ts:21-36`, `pdf-template.ts:1-144`, `comando.tsx:330-346`
  - Critério de pronto: RN-37; arquivo que não é imagem aparece na lista sem miniatura
  - Confiança: 🟢 (trecho de `:40-60` lido por amostra; ver Lacuna 15 do `requirements.md`)

- [ ] T-35, **Rótulos legíveis no detalhe e no PDF** (melhoria): dicionário de rótulos por campo (`qtdParadas` → "Quantidade de paradas") e de valores (`sim`/`nao`, `gearless`, `vvvf`…), compartilhado entre a tela, o PDF e o formulário
  - Origem no legado: `format.ts:6-34`, `pedido-comando.$token.tsx:258-330` (RN-38)
  - Critério de pronto: detalhe e PDF mostram os mesmos textos que o cliente viu no formulário
  - Confiança: 🟡 (depende de decisão)

### Auditoria e ciclo de vida

- [ ] T-36, **Gravar o evento `criado`** e o **ator** (`user_id`) nos eventos do vendedor (`criado`, `enviado`, `reaberto`); preencher `created_by` na criação e conferir o resultado da gravação da auditoria
  - Origem no legado: `client.ts:52-61`, `:88-91`, `:115-118`; `types.ts:43`; `comando.tsx:108` (RN-14; Lacuna 7)
  - Critério de pronto: todo pedido tem `criado` na linha do tempo; cada evento do vendedor mostra quem agiu; falha de auditoria aparece
  - Confiança: 🟡 (depende de decisão)

- [ ] T-37, **Auditoria sem derrubar a operação** (correção): gravar o evento e a mudança de status juntos (função no banco ou transação) e tratar falha de auditoria como aviso nas funções públicas
  - Origem no legado: `api.ts:96-101`, `:133-143`
  - Critério de pronto: falha na tabela de auditoria não devolve erro depois de o pedido já ter mudado de status
  - Confiança: 🟡 (depende de decisão; não li `supabase-rest.ts`)

- [ ] T-38, **Restringir a RLS** (correção): limitar leitura e escrita por papel ou por `created_by`; negar `DELETE` ao usuário comum
  - Origem no legado: `015.sql` (políticas `*_authenticated_all`) (Lacunas 2 e 3)
  - Critério de pronto: usuário sem permissão não lê nem apaga pedidos de outro
  - Confiança: 🟡 (depende de decisão)

- [ ] T-39, **Decidir o destino de `requisition_id`** e da exclusão de pedido: ligar o pedido a uma requisição (e a Cotação, Aprovação e Compra) ou remover a coluna; tela de exclusão ou arquivamento
  - Origem no legado: `types.ts:16`, `015.sql`, `client.ts:123-126` (RN-13; Lacunas 8 e 12)
  - Critério de pronto: decisão registrada; sem coluna ou função órfã
  - Confiança: 🟡 (depende de decisão)

- [ ] T-40, **Paginar a lista** e aplicar o filtro de status no servidor
  - Origem no legado: `client.ts:11-24`, `comando.tsx:205-208`
  - Critério de pronto: lista carrega em páginas; contadores continuam corretos
  - Confiança: 🟡 (melhoria)

## Tarefas de Teste

> Não há teste de M7 no legado (nenhum `*.test.*` cita `comando`). Todas as tarefas abaixo são novas.

- [ ] TT-01, Criar pedido: nome e telefone obrigatórios; número `QC-AAAA-NNNN` e token gerados; status `rascunho`
- [ ] TT-02, `getPedidoPublico`: `rascunho` recusado; expirado recusado; `enviado` vira `visualizado` com auditoria e IP; segunda abertura não grava de novo; token inexistente
- [ ] TT-03, `enviarRespostasPublico`: grava `respondido` e auditoria; segunda chamada recusada; `rascunho` e expirado recusados
- [ ] TT-04, `uploadAnexoPublico`: 10 MB aceito, acima recusado; nome sanitizado; pedido `respondido` e expirado recusados; `rascunho` aceito (comportamento atual; muda com T-20)
- [ ] TT-05, `removerAnexoPublico`: remove arquivo e linha; anexo de outro pedido devolve `ok: true` sem apagar
- [ ] TT-06, Reabrir: volta a `enviado`, renova 7 dias, mantém respostas, grava `reaberto`
- [ ] TT-07, Formulário: `validateStep` de cada etapa (casos "sim" e "não" em encoder, porta de cabina e porta de pavimento)
- [ ] TT-08, Cálculos: `caboManobra` (cinco campos + 10000, vazio sem campos) e limite de paradas (vidro 10, inox 21)
- [ ] TT-09, `mergeSection`: ignora chave desconhecida e nulos; padrão nas faltantes
- [ ] TT-10, `humanizeKey` e `humanizeValue` (booleano, lista, objeto, vazio)
- [ ] TT-11, `buildComandoPdfHtml`: seções vazias omitidas; `andares` ordenado por pavimento; rótulos de anexo; valor com `<script>` e `<img onerror>` escapado (depende de T-22)
- [ ] TT-12, Telefone: `(11) 91234-5678` vira `5511912345678`; número com 12 ou mais dígitos fica como veio
- [ ] TT-13, Gateway fora do ar: cai no `wa.me` com a mensagem pronta
- [ ] TT-14, `enviarWhatsAppComando` sem sessão é recusado (depende de T-21)
- [ ] TT-15, Reenviar link vencido renova o prazo (depende de T-15)
- [ ] TT-16, Revalidação de todas as etapas no envio (depende de T-31)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Conferir em produção se o bucket `comando-anexos` existe com as mesmas regras da `015` (privado, 10 MB, tipos, política de leitura), e corrigir ADR-011, ADR-016 e `code-analysis.md` (L8)
  - Origem no legado: `015.sql`, ADR-011, ADR-016
  - Confiança: 🔴 (consulta à produção não executada)
- [ ] TM-02, Listar `comando_pedidos` com `created_by` nulo (consequência de `createComandoPedido` não o enviar) e decidir se retroage
  - Origem no legado: `client.ts:52-61`
  - Confiança: 🟡
- [ ] TM-03, Conferir `comando_auditoria` com `evento` fora dos cinco valores e pedidos `visualizado` ou `respondido` sem o evento correspondente (falha de auditoria, T-37)
  - Origem no legado: `015.sql` (`evento text`), `api.ts:96-143`
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-04, **Rotacionar a chave do gateway Evolution** se o valor padrão do código (`<chave padrão fixa no código>`) estiver em uso em produção, e tirá-lo do histórico de leitura do repositório
  - Origem no legado: `api.ts:47-53`
  - Confiança: 🔴 (uso em produção não conferido)
- [ ] TM-05, Varrer `respostas` e `comando_anexos.file_name` por marcação HTML (`<`, `>`) antes de qualquer reemissão de PDF, e revisar quem baixou PDFs de pedidos suspeitos
  - Origem no legado: `pdf-template.ts:40-111` (T-22)
  - Confiança: 🔴 (consulta não executada)
- [ ] TM-06, Arquivos órfãos em `comando-anexos` (sem linha em `comando_anexos`) por falha no `DELETE` ou no `INSERT` após o upload
  - Origem no legado: `api.ts:196-209`, `:231-241`
  - Confiança: 🔴 (consulta ao Storage não executada)
- [ ] TM-07, Pedidos já `enviado` ou `visualizado` com `expires_at` vencido: decidir se renova ou se o vendedor reenvia (T-15)
  - Origem no legado: `client.ts:70-94`
  - Confiança: 🟡

## Ordem Sugerida

1. T-01 a T-04: banco e bucket.
2. T-05, T-06 e T-08: tipos, utilitários e client.
3. T-16, T-17, T-18 e T-19: server functions públicas.
4. T-23 a T-30: formulário público de ponta a ponta.
5. T-07, T-09, T-10, T-11, T-12 e T-13: painel interno.
6. T-34: PDF.
7. Segurança, logo depois do caminho mínimo, antes de expor o link a clientes reais: T-21, T-22 e T-20.
8. T-36 a T-40, T-14, T-15, T-31, T-32, T-33 e T-35: melhorias que dependem de decisão.

Bloqueios: T-34 e T-22 dependem da unit `pdf` (`renderHtmlToPdfBlob`). T-13 e T-21 dependem do gateway Evolution (fora do escopo desta unit). T-05 cruza com `approvals` e `purchases` por causa do tipo `JsonValue`. T-38 depende da unit `autenticacao-e-papeis`.

## Lacunas Pendentes (🔴)

1. **WhatsApp sem sessão (T-21):** quem pode chamar? A chave padrão ainda vale em produção?
2. **RLS aberta (T-38):** é intencional?
3. **Papel de acesso a `/comando`:** quem pode ver?
4. **Validação no servidor (T-20):** esquema, tamanhos e tipos.
5. **Escape no PDF (T-22):** reproduzir a execução; definir o `sandbox` do iframe (unit `pdf`).
6. **Rascunho do cliente (T-32):** perder o preenchido é aceitável?
7. **Evento `criado` e ator (T-36):** gravar?
8. **`requisition_id` (T-39):** há plano de ligar o pedido ao fluxo V2 a V5?
9. **Prazo ao reenviar (T-15):** renovar?
10. **Domínio do link:** `maroon-dove-178367.hostingersite.com` ainda vale?
11. **Tipos de anexo (T-20):** política para PDF e outros formatos.
12. **Exclusão (T-39):** sem tela, é intencional?
13. **Rótulos (T-35):** valores crus e camelCase no PDF e no detalhe.
14. **Testes:** M7 não tem nenhum.
15. **Cobertura:** não li o JSX dos campos das etapas 2 a 8 do formulário público (`:840` a `:1427`), os campos escondidos por respostas "não", nem `supabase-rest.ts`; `code-analysis.md` (L8), ADR-011 e ADR-016 contradizem a migração `015` sobre o bucket.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token e papel em `enviarWhatsAppComando` e restringir o destinatário ao telefone do pedido.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
