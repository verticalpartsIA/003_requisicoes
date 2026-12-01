# quadro-comando-m7

> Spec `requirements.md` da unit **M7 — Quadro de Comando** (formulário técnico de elevador).
> Fontes lidas: `src/features/comando/{api,client,types,format,pdf}.ts` (por inteiro), `src/routes/comando.tsx` (por inteiro), `database/015_comando_quadro_pedidos.sql` (por inteiro), `src/routes/pedido-comando.$token.tsx` (estados, validação, envio, anexos e `useEffect`s; **não** li o JSX dos campos das etapas 2 a 8) e o início de `pdf-template.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M7 é **arquitetonicamente separado** de M1 a M6: não cria `requisitions` nem passa por V2 a V5. Um vendedor interno cadastra um pedido (cliente + telefone), envia ao cliente um **link com token** por WhatsApp, e o cliente, **sem login**, preenche um formulário técnico em 8 etapas sobre o quadro de comando do elevador (comerciais, motor, encoder, botoeira, portas, distâncias, observações), podendo anexar fotos e arquivos. O vendedor vê as respostas, baixa um PDF e pode **reabrir** o pedido para nova resposta. 🟢

Há uma coluna `requisition_id` em `comando_pedidos`, mas **nada no código lido a preenche**. 🟢 (`types.ts:16`, `015.sql`; busca em `src/features/comando` e `comando.tsx`)

## Responsabilidades

- Painel interno `/comando`: listar pedidos com filtro por status, criar pedido, ver detalhe, copiar link, enviar ou reenviar por WhatsApp, abrir o formulário público, baixar PDF e reabrir. 🟢
- Formulário público `/pedido-comando/$token`: carregar o pedido pelo token, mostrar 8 etapas, validar por etapa e enviar as respostas. 🟢
- Anexos do formulário: enviar e remover arquivos por seção, pelo servidor, para o bucket privado `comando-anexos`. 🟢
- Máquina de status `rascunho → enviado → visualizado → respondido`, com reabertura (`respondido → enviado`). 🟢
- Trilha em `comando_auditoria` (criado, enviado, visualizado, respondido, reaberto) com IP e user-agent nos eventos do cliente. 🟢
- Gerar o PDF do formulário respondido, no navegador, a partir do HTML do template. 🟢
- Enviar a mensagem pelo gateway de WhatsApp (Evolution) com queda para `wa.me`. 🟢

## Regras de Negócio

### Pedido e ciclo de vida

- **RN-01** — Todo pedido nasce `rascunho`, com `numero_documento` (`QC-AAAA-NNNN`, sequência no banco) e `token` (24 bytes aleatórios em hex) gerados pelo **banco**. 🟢 (`015.sql`, `client.ts:52-61`)
- **RN-02** — Para criar: nome e telefone do cliente são obrigatórios (`trim`); e-mail, número do projeto e observações internas são opcionais; as observações internas **não** aparecem no formulário público. 🟢 (`comando.tsx:249-268`)
- **RN-03** — O formulário público **não funciona em `rascunho`**: "Este formulário ainda não foi enviado pelo vendedor." 🟢 (`api.ts:91`)
- **RN-04** — Enviar (`rascunho → enviado`) grava `enviado_at`, `enviado_by` e `expires_at = hoje + 7 dias`, e um evento `enviado`. O envio só marca `enviado` quando o vendedor aciona "Enviar via WhatsApp"; "Copiar link" **não** muda o status. 🟢 (`client.ts:70-94`, `comando.tsx:281-305`)
- **RN-05** — **Reenviar** um pedido que já saiu de `rascunho` apenas manda a mensagem de novo: **não renova** `expires_at`. Só a reabertura renova o prazo. 🟢 (`comando.tsx:297-322`)
- **RN-06** — O link **expira** quando `expires_at` é anterior a agora: a abertura, o envio de respostas e o upload de anexos recusam com "Este link expirou…". `removerAnexoPublico` **não** confere expiração. 🟢 (`api.ts:39-41`, `:92`, `:128`, `:168`, `:214-222`)
- **RN-07** — Primeira abertura com status `enviado` muda para `visualizado`, grava `visualizado_at` e o evento `visualizado` (IP e user-agent). Aberturas seguintes não geram evento. 🟢 (`api.ts:94-103`)
- **RN-08** — Enviar respostas grava `respostas` (JSON livre), `status = 'respondido'`, `respondido_at` e o evento `respondido`. Pedido já `respondido` recusa: "Este formulário já foi respondido…". 🟢 (`api.ts:121-146`)
- **RN-09** — O envio de respostas **não valida o conteúdo no servidor** (`z.record(z.unknown())`): qualquer objeto com o token vale; as regras de obrigatoriedade existem só na tela. 🟢 (`api.ts:116-119`)
- **RN-10** — **Reabrir** só aparece com status `respondido`: volta a `enviado`, grava `reaberto_at`, `reaberto_by`, renova `expires_at` (+7 dias) e grava o evento `reaberto`. As respostas anteriores **são mantidas** e o formulário as reabre preenchidas. 🟢 (`comando.tsx:657-677`, `client.ts:97-121`, `pedido-comando.$token.tsx:553-562`)
- **RN-11** — Pedido `respondido` aberto pelo cliente mostra "Formulário já respondido" e não permite editar. 🟢 (`pedido-comando.$token.tsx:562`, `:751-768`)
- **RN-12** — O código **não** trata o estado do link na reabertura: um pedido reaberto volta a `enviado`, e a primeira nova abertura o muda de novo para `visualizado`, com novo evento. 🟡 (consequência de RN-07 e RN-10)
- **RN-13** — Existe a ação de **excluir** pedido no client (`excluirComandoPedido`), mas **nenhuma tela a chama**. 🟢 (`client.ts:123-126`; busca em `comando.tsx`)
- **RN-14** — O evento `criado` existe no tipo e no rótulo, mas **nenhum código o grava**: a linha do tempo de um pedido começa em `enviado`. 🟢 (`types.ts:43`, `comando.tsx:108`; `createComandoPedido` só insere o pedido)

### Formulário público (etapas)

- **RN-15** — São 8 etapas, nesta ordem: Comerciais, Motor, Encoder, Botoeira, Porta Cabina, Porta Pavimento, Distâncias, Observações. O botão de etapa só permite **voltar**. 🟢 (`:332-341`, `:821-823`)
- **RN-16** — Comerciais: vendedor, solicitante, quantidade de produto (maior que zero) e quantidade de paradas (maior que zero) são obrigatórios; empresa, data da solicitação (padrão hoje) e observações são opcionais. A quantidade de produto nasce "1". 🟢 (`:148-156`, `:627-632`)
- **RN-17** — Motor: tipo, cinco dados elétricos (potência, tensão, corrente, frequência, rotação) e dois dados de freio (tensão e tipo) obrigatórios; velocidade opcional. 🟢 (`:633-639`)
- **RN-18** — Encoder: "possui?" obrigatório; com "sim", tipo, PPR (e valor próprio se "outro") e modelo são obrigatórios. 🟢 (`:640-648`)
- **RN-19** — Botoeira: tipo de cabina, modelo do botão (só inox), "display sobre a porta?", "botoeira sem display?" e "botoeira com display?" obrigatórios. 🟢 (`:649-655`)
- **RN-20** — Porta de cabina: "possui?" obrigatório; com "sim", quantidade, tensão do módulo e acionamento obrigatórios. Porta de pavimento: "possui?" obrigatório; com "sim", quantidade de pavimentos e acionamento obrigatórios. 🟢 (`:656-670`)
- **RN-21** — Distâncias e Observações **não têm validação**: podem seguir vazias. 🟢 (`:625-672`)
- **RN-22** — **Cálculo automático:** `caboManobra` = soma de cinco distâncias (`quadroFuroLaje`, `ultimaAltura`, `percursoTotal`, `alturaPoco`, `alturaCabina`) **+ 10000** (mm, fixo), mostrado só se algum campo estiver preenchido. 🟢 (`:588-611`)
- **RN-23** — **Sincronia de paradas:** as paradas da botoeira de cabina copiam as "paradas" da etapa 1, limitadas a **10** com botoeira de vidro e **21** com inox; a lista de distâncias por andar tem uma linha por parada. 🟢 (`:574-586`, `:613-619`)
- **RN-24** — Ao carregar, as respostas salvas são mescladas **campo a campo** sobre os padrões, ignorando chaves desconhecidas e valores nulos. 🟢 (`:235-243`)
- **RN-25** — Não há **rascunho parcial**: nada é salvo no servidor nem no navegador entre etapas; fechar a página antes do envio perde o preenchido (os anexos já enviados ficam). 🟢 (busca por `localStorage`/`sessionStorage` na rota: nenhum uso)
- **RN-26** — Só o envio final (`handleSubmit`) grava as respostas, e ele revalida **apenas a etapa atual** (a última), não as anteriores. 🟢 (`:695-698`)

### Anexos

- **RN-27** — Anexos são enviados por seção (`motor_plaqueta1`, `motor_plaqueta2`, `encoder_foto1`, `encoder_foto2`, `botoeira_logo`, entre outras). A tela avisa "máx. 10MB" e o servidor recusa acima de 10 MB. 🟢 (`:435`, `api.ts:150-174`, `pdf-template.ts:14-20`)
- **RN-28** — O arquivo viaja em **base64** pela server function e é gravado em `comando-anexos/<token>/<timestamp>_<nome sanitizado>` (só `A-Za-z0-9._-` é mantido); o `file_name` original fica na tabela. 🟢 (`api.ts:171-208`)
- **RN-29** — O **bucket é criado pela migração 015**: privado, limite de 10 MB e tipos permitidos `image/jpeg`, `image/png`, `image/webp`, `application/pdf`; só `authenticated` lê. O servidor **não** valida o tipo; a restrição fica no bucket. 🟢 (`015.sql`, final; `api.ts` sem lista)
- **RN-30** — Upload recusa pedido expirado ou `respondido`, mas **aceita `rascunho`** (não confere esse status). 🟢 (`api.ts:163-169`)
- **RN-31** — Remover anexo: recusa se `respondido`, apaga o arquivo no Storage e a linha; anexo inexistente ou de outro pedido devolve `ok: true` sem erro. 🟢 (`api.ts:214-244`)
- **RN-32** — A remoção de arquivo no Storage **não confere o resultado** do `DELETE`; se falhar, a linha some e o arquivo fica. 🟢 (`api.ts:231-241`)

### Envio por WhatsApp

- **RN-33** — A mensagem é: "Olá! Segue o formulário técnico `<número>` para levantamento do seu Quadro de Comando de Elevador… link … válido por 7 dias…". 🟢 (`client.ts:134-140`)
- **RN-34** — O telefone é normalizado: só dígitos; com até 11 dígitos recebe prefixo `55`. 🟢 (`api.ts:63-64`, `client.ts:142-146`)
- **RN-35** — O envio direto vai pela API Evolution (`/message/sendText/<instância>`); se falhar, a tela mostra "Gateway indisponível" e abre o `wa.me` com a mensagem pronta. 🟢 (`comando.tsx:309-322`, `api.ts:66-78`)
- **RN-36** — O pedido é marcado `enviado` **antes** do envio; se o WhatsApp falhar e o usuário fechar o `wa.me`, o pedido fica `enviado` sem que a mensagem tenha saído. 🟡 (`comando.tsx:297-322`)

### PDF e apresentação

- **RN-37** — "Baixar PDF" só aparece com status `respondido`. O PDF mostra cabeçalho do cliente, seções com campos preenchidos (rótulo = chave humanizada, valor = `humanizeValue`), anexos e imagens por URL assinada de 300 s. Arquivos que não são imagem aparecem na lista, sem miniatura. 🟢 (`comando.tsx:657-667`, `pdf.ts:21-36`, `pdf-template.ts`)
- **RN-38** — `humanizeKey` troca `_` por espaço e coloca a inicial maiúscula (`qtdParadas` vira "Qtdparadas", sem separar camelCase); `humanizeValue` transforma booleano em "Sim/Não" e lista em texto com vírgulas. Os valores de rádio (`sim`, `nao`, `vidro`, `inox`, `gearless`…) saem **crus**, sem os rótulos da tela. 🟢 (`format.ts`; chaves camelCase em `pedido-comando.$token.tsx:48-143`) 🟡 O efeito visual exato depende do JSX que não li.
- **RN-39** — A lista interna filtra por status no cliente (todos os pedidos são carregados) e mostra número, cliente, telefone, status, criação e expiração. 🟢 (`comando.tsx:177-208`, `:419-512`)
- **RN-40** — O detalhe mostra a linha do tempo da auditoria, as respostas por seção (`COMANDO_SECOES`) e os anexos por seção, com link assinado de 3600 s. Seções fora de `COMANDO_SECOES` e respostas de chave desconhecida **não aparecem** no detalhe. 🟢 (`comando.tsx:115-151`, `:680-752`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Criar pedido com cliente e telefone | Must | RN-01 e RN-02; pedido `rascunho` com número `QC-AAAA-NNNN` |
| RF-02 | Enviar o link ao cliente por WhatsApp e marcar `enviado` | Must | RN-04, RN-33 a RN-35 |
| RF-03 | Abrir o formulário pelo token e marcar `visualizado` | Must | RN-03, RN-06, RN-07 |
| RF-04 | Preencher e validar o formulário em 8 etapas | Must | RN-15 a RN-23 |
| RF-05 | Enviar respostas e marcar `respondido` | Must | RN-08, RN-11 |
| RF-06 | Anexar e remover arquivos por seção | Should | RN-27 a RN-32 |
| RF-07 | Reabrir pedido respondido | Should | RN-10 |
| RF-08 | Registrar a trilha de auditoria | Must | eventos `enviado`, `visualizado`, `respondido`, `reaberto` |
| RF-09 | Listar e filtrar pedidos por status | Must | RN-39 |
| RF-10 | Ver detalhe com respostas, anexos e histórico | Must | RN-40 |
| RF-11 | Baixar o PDF do pedido respondido | Should | RN-37 |
| RF-12 | Copiar o link e abrir o formulário público | Could | "Copiar link" e "Abrir formulário público" |
| RF-13 | Excluir pedido | Won't | `excluirComandoPedido` existe, sem tela (RN-13) |
| RF-14 | Vincular o pedido a uma requisição | Won't | `requisition_id` sem uso (ver Lacuna 8) |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | A proteção da página pública é o **token** (24 bytes, 192 bits); não há sessão, captcha nem limite de tentativas | `015.sql` (`gerar_token_comando`), `api.ts:83-110` | 🟢 |
| Segurança | As funções públicas rodam com **service role**, que ignora RLS; qualquer erro de validação vira acesso total ao pedido do token | `api.ts:1-5`, `:86`, `:196` | 🟢 |
| Segurança | RLS das três tabelas: `for all to authenticated using (true)`; **qualquer usuário autenticado** lê, altera e apaga qualquer pedido, anexo e auditoria | `015.sql` (políticas `*_authenticated_all`) | 🟢 |
| Segurança | O painel `/comando` não confere papel: entra quem estiver autenticado (como o resto do app) | `comando.tsx:153-154`; sem checagem de `role` | 🟡 |
| Segurança | **`enviarWhatsAppComando` não exige sessão e não valida destinatário nem texto**: manda qualquer texto (até 4000 caracteres) a qualquer telefone pelo número da empresa | `api.ts:55-79` | 🟢 |
| Segurança | O gateway tem **URL, chave e instância padrão embutidas no código** (`http://72.61.48.156:8080`, chave `<chave padrão fixa no código>`, instância `pv360`) quando as variáveis de ambiente faltam | `api.ts:47-53` | 🟢 |
| Segurança | Dados do cliente (nome, telefone, e-mail) trafegam no WhatsApp e ficam no banco; os anexos ficam em bucket privado, lidos por URL assinada | `015.sql`, `comando.tsx:122-126` | 🟢 |
| Segurança | O HTML do PDF é montado por **interpolação de texto**, e não há escape de `<`, `>`, `&` nem aspas nos valores de `respostas` (preenchidas por um cliente sem login); o HTML é renderizado no navegador do vendedor | `pdf-template.ts` (sem função de escape; `fld`, `card`) | 🟡 (risco; não testei a execução; a renderização é em iframe oculto, ver `pdf` unit) |
| Integridade | `visualizado` e `respondido` são `PATCH` seguidos de um `INSERT` de auditoria, sem transação; falha da auditoria **derruba** a operação já feita | `api.ts:96-101`, `:133-143` | 🟢 |
| Integridade | Duas respostas simultâneas passam pela checagem de `respondido` e ambas gravam; a última vence | `api.ts:129-141` | 🟡 |
| Integridade | `numero_documento` único por sequência; o prefixo do ano usa a data do servidor, mas a sequência **não reinicia por ano** | `015.sql` | 🟢 |
| Performance | Upload de até 10 MB em base64 (cerca de 13,3 MB) por chamada de server function | `api.ts:150-175` | 🟢 |
| Performance | A lista carrega **todos** os pedidos sem paginação | `client.ts:11-24` | 🟢 |
| Privacidade | O IP e o user-agent do cliente são gravados na auditoria (`x-forwarded-for`), sem aviso na tela lido | `api.ts:14-18`, `:25-36` | 🟡 |
| Usabilidade | Etapas com barra de progresso, rolagem ao topo, rádios com altura mínima de 44 px no celular | `pedido-comando.$token.tsx:373`, `:687-693`, `:808` | 🟢 |
| Disponibilidade | Queda do gateway cai em `wa.me`, sem retry | `comando.tsx:317-322` | 🟢 |

> Inferido a partir do código. Validar com a engenharia e a segurança da informação.

## Critérios de Aceitação

```gherkin
Cenário: Criar pedido
  Dado o nome "Elevadores Alfa" e o telefone "(11) 91234-5678"
  Quando o vendedor clica em "Criar Pedido"
  Então é criado um pedido "rascunho" com número "QC-AAAA-NNNN" e um token
  E o detalhe do pedido abre

Cenário: Cliente ou telefone em branco
  Dado nome ou telefone em branco
  Quando o vendedor tenta criar
  Então vê "Informe o nome do cliente." ou "Informe o telefone do cliente."

Cenário: Enviar o link
  Dado um pedido "rascunho"
  Quando o vendedor clica em "Enviar via WhatsApp"
  Então o pedido vira "enviado", com prazo de 7 dias, e o evento "enviado" é gravado
  E a mensagem sai pelo gateway ou o wa.me é aberto

Cenário: Rascunho não abre
  Dado um pedido "rascunho"
  Quando o cliente abre o link
  Então vê "Este formulário ainda não foi enviado pelo vendedor."

Cenário: Link expirado
  Dado um pedido com prazo vencido
  Quando o cliente abre o link
  Então vê "Este link expirou. Solicite um novo link ao vendedor responsável."

Cenário: Primeira visualização
  Dado um pedido "enviado" dentro do prazo
  Quando o cliente abre o link
  Então o pedido vira "visualizado" e o evento "visualizado" registra IP e user-agent

Cenário: Etapa de motor incompleta
  Dado o tipo de motor escolhido e a tensão do freio em branco
  Quando o cliente clica em "Próximo"
  Então vê "Preencha os dados do freio." e não avança

Cenário: Cabo de manobra
  Dado distâncias de 1000, 2000, 3000, 4000 e 5000 mm
  Quando o cliente as preenche
  Então o cabo de manobra mostra 25000 (15000 + 10000)

Cenário: Paradas da botoeira
  Dado 15 paradas e botoeira de vidro
  Quando o cliente chega à etapa "Botoeira"
  Então as paradas da cabina mostram 10 (limite do vidro)

Cenário: Enviar respostas
  Dado o formulário completo
  Quando o cliente envia
  Então o pedido vira "respondido" e o evento "respondido" é gravado
  E o cliente vê "Recebemos suas respostas!"

Cenário: Responder duas vezes
  Dado um pedido "respondido"
  Quando o cliente abre o link de novo
  Então vê "Formulário já respondido"

Cenário: Anexo grande demais
  Dado um arquivo de 12 MB
  Quando o cliente o escolhe
  Então vê "Arquivo muito grande (máximo 10MB)."

Cenário: Reabrir
  Dado um pedido "respondido"
  Quando o vendedor clica em "Reabrir para o cliente"
  Então o pedido volta a "enviado", com novo prazo de 7 dias
  E o cliente vê o formulário com as respostas anteriores preenchidas

Cenário: PDF
  Dado um pedido "respondido" com fotos
  Quando o vendedor clica em "Baixar PDF"
  Então baixa "<número>-quadro-comando.pdf" com as seções preenchidas e as imagens

Cenário: Gateway fora do ar
  Dado o gateway de WhatsApp indisponível
  Quando o vendedor envia
  Então vê "Gateway indisponível — abrindo WhatsApp Web com a mensagem pronta."
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar pedido, enviar link, responder, `respondido` | Must | Caminho único do módulo |
| Validação por etapa e cálculos automáticos | Must | Regras explícitas do formulário |
| Expiração e bloqueio de `rascunho` e `respondido` | Must | Única barreira da página pública |
| Auditoria de eventos | Must | Rastro do cliente sem login |
| Lista, filtro e detalhe | Must | Operação diária do vendedor |
| Anexos | Should | Fotos de plaqueta ajudam, mas não são obrigatórias |
| Reabrir | Should | Único caminho para corrigir uma resposta |
| PDF | Should | Documento de engenharia |
| Fallback `wa.me` | Should | Alternativa ao gateway |
| Excluir pedido | Won't | Sem tela |
| `requisition_id` | Won't | Sem uso |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Rota pública da WhatsApp sem sessão:** `enviarWhatsAppComando` aceita qualquer telefone e texto sem login, usa o número da empresa e traz URL e chave padrão no código. Quem deve poder chamá-la? A chave padrão ainda é válida em produção? 🔴
2. **RLS aberta:** qualquer usuário autenticado lê e apaga todos os pedidos de todos os vendedores. É intencional (equipe de engenharia pequena) ou deveria filtrar por `created_by` ou por papel?
3. **Papel de acesso:** quem pode ver `/comando`? Hoje qualquer perfil autenticado.
4. **Validação no servidor:** as respostas não são validadas no servidor (RN-09); o PDF e o detalhe confiam no JSON.
5. **Escape no PDF:** o template interpola valores do cliente sem escape. Confirmar a execução em um teste (a unit `pdf` define o iframe).
6. **Rascunho do cliente:** perder o preenchido ao fechar a página é aceitável num formulário de 8 etapas e dezenas de campos?
7. **Evento `criado`:** o tipo e o rótulo existem, mas ninguém grava. Gravar na criação?
8. **`requisition_id`:** o campo existe e a ideia parece ser ligar o pedido a uma requisição. Há plano? Hoje o pedido não entra em Cotação, Aprovação nem Compra.
9. **Renovação do prazo:** reenviar não renova `expires_at` (RN-05); o vendedor reenvia um link já vencido sem perceber.
10. **Link do formulário:** `comandoPublicUrl` cai em `https://maroon-dove-178367.hostingersite.com` fora do navegador; confirmar o domínio atual.
11. **Anexos:** o servidor não valida tipo; o bucket aceita só JPG, PNG, WEBP e PDF, mas o formulário diz "PNG · JPG · WEBP" e o PDF só mostra miniatura de imagem. Arquivo de outro tipo falha no Storage com erro bruto. 🟡
12. **Exclusão:** sem tela de exclusão, pedidos de teste não saem. É intencional?
13. **Rótulos no PDF e no detalhe:** valores crus (`sim`, `nao`, `gearless`) e chaves camelCase mal separadas (RN-38). Falta ou escolha? 🟡
14. **Testes:** não há teste de M7 (nenhum arquivo `*.test.*` cita `comando`).
15. **Cobertura:** não li o JSX dos campos das etapas 2 a 8 de `pedido-comando.$token.tsx` (linhas 840 a 1582), nem o fim de `pdf-template.ts`; há campos e textos de ajuda ali que esta spec não descreve. `JsonValue` é importado de `features/comando/types` por `approvals` e `purchases` (dependência cruzada de tipo).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/comando.tsx` | `ComandoPage`, `handleCreate`, `handleSendWhatsApp`, `handleReabrir`, `handleDownloadPdf`, `StorageDownloadLink` | 🟢 |
| `src/features/comando/client.ts` | `listComandoPedidos`, `getComandoPedidoDetalhe`, `createComandoPedido`, `marcarComandoPedidoEnviado`, `reabrirComandoPedido`, `excluirComandoPedido`, `comandoPublicUrl`, `comandoWhatsAppMessage`, `comandoWhatsAppLink` | 🟢 |
| `src/features/comando/api.ts` | `getPedidoPublico`, `enviarRespostasPublico`, `uploadAnexoPublico`, `removerAnexoPublico`, `enviarWhatsAppComando`, `registrarAuditoria`, `isExpired`, `evolutionConfig` | 🟢 |
| `src/features/comando/types.ts` | `ComandoPedido`, `ComandoAnexo`, `ComandoAuditoria`, `COMANDO_SECOES`, `COMANDO_STATUS_LABELS`, `COMANDO_LINK_EXPIRATION_DAYS` | 🟢 |
| `src/features/comando/format.ts` | `humanizeKey`, `humanizeValue` | 🟢 |
| `src/features/comando/pdf.ts` | `generateComandoPdf` | 🟢 |
| `src/features/comando/pdf-template.ts` | `buildComandoPdfHtml` | 🟡 (lido o início e o resumo) |
| `src/routes/pedido-comando.$token.tsx` | `PedidoComandoPage`, `validateStep`, `handleSubmit`, `FileUploadField`, `mergeSection`, efeitos de cálculo | 🟡 (JSX das etapas 2 a 8 não lido) |
| `database/015_comando_quadro_pedidos.sql` | tabelas `comando_*`, enum, funções de token e número, RLS, bucket | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `enviarWhatsAppComando` deve verificar token e papel e limitar o destinatário (ex.: só o telefone do pedido).
- **P4 — Intencional.** A leitura e a exclusão de todos os pedidos por qualquer autenticado, e o acesso de qualquer perfil a `/comando`, são **aceitos** (intencional).
- **P14 — Intencional.** O M7 **continua isolado**: sem ligação a requisição, sem tela de exclusão, sem validação das respostas no servidor (decisão confirmada).
- **P15 — Investigar.** Se a chave padrão do gateway ainda vale e se o aviso de SLA está enviando fica **🔴 em investigação**.
