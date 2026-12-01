# Fluxo 5 — Quadro de Comando (M7): formulário técnico do elevador

> User stories derivadas da unit `quadro-comando-m7` (`requirements.md`, regras `RN-xx`).
> Papéis: **Vendedor** (usuário interno que abre `/comando`), **Cliente** (quem recebe o link e abre `/pedido-comando/<token>`, sem login) e **Admin**.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Referências `RN-xx` apontam para `quadro-comando-m7/requirements.md`.
> O M7 é separado de M1 a M6: tem tabelas próprias (`comando_pedidos`, `comando_anexos`, `comando_auditoria`) e **não entra** em cotação, aprovação nem compra. (🟢 RN-01 e lacuna 8)

## Visão do fluxo

```
rascunho ──enviar via WhatsApp──→ enviado ──cliente abre──→ visualizado ──cliente responde──→ respondido
                                     ↑                                                          │
                                     └───────────────────── reabrir (vendedor) ─────────────────┘
(o link vale 7 dias a partir do envio ou da reabertura)
```

## Épico 1 — O vendedor cria e envia o pedido

### US-01 — Criar um pedido
**Como** vendedor, **quero** criar um pedido de Quadro de Comando com os dados do cliente, **para** enviar o formulário técnico a ele.
- Critérios de aceite:
  - Dado o formulário de criação, quando faltam o nome ou o telefone do cliente, então o pedido não é criado. (RN-02) 🟢
  - Dado e-mail, número do projeto e observações internas, então são opcionais, e as observações internas **não** aparecem no formulário público. (RN-02) 🟢
  - Dada a criação, então o pedido nasce `rascunho`, com número `QC-AAAA-NNNN` e token de 24 bytes aleatórios, ambos gerados pelo banco. (RN-01) 🟢
  - 🟡 O evento `criado` existe no tipo e no rótulo, mas nada o grava: a linha do tempo começa em `enviado` (RN-14).

### US-02 — Enviar o link ao cliente por WhatsApp
**Como** vendedor, **quero** mandar o formulário ao cliente pelo WhatsApp, **para** ele preencher sem precisar de acesso ao sistema.
- Critérios de aceite:
  - Dado o botão "Enviar via WhatsApp", então o pedido vai de `rascunho` a `enviado`, grava `enviado_at`, `enviado_by` e `expires_at` (hoje + 7 dias), e o evento `enviado`. (RN-04) 🟢
  - Dado "Copiar link", então o status **não** muda. (RN-04) 🟢
  - Dada a mensagem, então ela traz o número do formulário, o link e o aviso de validade de 7 dias. (RN-33) 🟢
  - Dado o telefone, então só os dígitos são usados e, com até 11 dígitos, recebe o prefixo `55`. (RN-34) 🟢
  - Dado que o gateway falha, então a tela mostra "Gateway indisponível" e abre o `wa.me` com a mensagem pronta. (RN-35) 🟢
  - 🟡 O pedido é marcado `enviado` antes do envio: se o WhatsApp falhar e eu fechar o `wa.me`, ele fica `enviado` sem a mensagem ter saído (RN-36).

### US-03 — Reenviar o link
**Como** vendedor, **quero** reenviar o link ao cliente, **para** lembrá-lo de responder.
- Critérios de aceite:
  - Dado um pedido que já saiu de `rascunho`, então reenviar só manda a mensagem de novo. (RN-05) 🟢
  - Dado o reenvio, então o prazo **não** é renovado; só a reabertura o renova. (RN-05) 🟢
  - 🔴 O vendedor pode reenviar um link já vencido sem perceber (lacuna 9).

## Épico 2 — O cliente abre e preenche o formulário

### US-04 — Abrir o formulário pelo link
**Como** cliente, **quero** abrir o link que recebi, **para** preencher os dados técnicos do meu elevador.
- Critérios de aceite:
  - Dado o link de um pedido em `rascunho`, então vejo "Este formulário ainda não foi enviado pelo vendedor." (RN-03) 🟢
  - Dado um link vencido (`expires_at` anterior a agora), então a abertura, o envio de respostas e o upload de anexos recusam com "Este link expirou…". (RN-06) 🟢
  - Dado a primeira abertura de um pedido `enviado`, então ele passa a `visualizado`, grava `visualizado_at` e o evento `visualizado` com IP e user-agent; as aberturas seguintes não geram evento. (RN-07) 🟢
  - Dado um pedido `respondido`, então vejo "Formulário já respondido" e não posso editar. (RN-11) 🟢

### US-05 — Preencher o formulário em 8 etapas
**Como** cliente, **quero** responder o formulário por etapas, **para** informar tudo sem me perder.
- Critérios de aceite:
  - Dadas as 8 etapas (Comerciais, Motor, Encoder, Botoeira, Porta Cabina, Porta Pavimento, Distâncias, Observações), então só posso **voltar** pelo botão de etapa. (RN-15) 🟢
  - Dada a etapa Comerciais, então vendedor, solicitante, quantidade de produto e quantidade de paradas (ambas maiores que zero) são obrigatórios; empresa, data (padrão hoje) e observações são opcionais. (RN-16) 🟢
  - Dada a etapa Motor, então tipo, cinco dados elétricos (potência, tensão, corrente, frequência, rotação) e dois dados de freio (tensão e tipo) são obrigatórios; velocidade é opcional. (RN-17) 🟢
  - Dada a etapa Encoder, então "possui?" é obrigatório e, com "sim", tipo, PPR (e valor próprio se "outro") e modelo também. (RN-18) 🟢
  - Dada a etapa Botoeira, então tipo de cabina, modelo do botão, "display sobre a porta?", "botoeira sem display?" e "botoeira com display?" são obrigatórios. (RN-19) 🟢
  - Dadas as portas de cabina e de pavimento, então "possui?" é obrigatório e, com "sim", quantidade e acionamento (e tensão do módulo na cabina). (RN-20) 🟢
  - Dadas as etapas Distâncias e Observações, então podem seguir vazias. (RN-21) 🟢
  - Dado que as respostas já existem (pedido reaberto), então o formulário abre preenchido, mesclando campo a campo e ignorando chaves desconhecidas. (RN-24) 🟢
  - 🔴 O envio final valida **só a etapa atual** (a última), não as anteriores (RN-26).
  - 🔴 Não há rascunho: fechar a página antes do envio perde tudo o que foi preenchido; os anexos já enviados ficam (RN-25, lacuna 6).

### US-06 — Cálculos automáticos do formulário
**Como** cliente, **quero** que o formulário calcule o que for possível, **para** errar menos.
- Critérios de aceite:
  - Dadas as distâncias (furo da laje, última altura, percurso total, altura do poço e altura da cabina), então o "cabo de manobra" é a soma delas **mais 10000 mm** fixos, mostrado só se algum campo estiver preenchido. (RN-22) 🟢
  - Dadas as paradas da etapa 1, então as paradas da botoeira de cabina as copiam, limitadas a 10 com botoeira de vidro e a 21 com inox; a lista de distâncias por andar tem uma linha por parada. (RN-23) 🟢

### US-07 — Anexar fotos e documentos
**Como** cliente, **quero** anexar fotos da plaqueta do motor, do encoder e da botoeira, **para** o vendedor conferir sem visitar.
- Critérios de aceite:
  - Dado o anexo, então ele é enviado por seção (`motor_plaqueta1`, `encoder_foto1`, `botoeira_logo`, entre outras) em base64, e o servidor recusa acima de 10 MB. (RN-27, RN-28) 🟢
  - Dado o upload, então ele recusa pedido vencido ou `respondido`. (RN-30) 🟢
  - Dado o tipo de arquivo, então o bucket só aceita JPG, PNG, WEBP e PDF; arquivo de outro tipo falha no Storage com erro bruto, porque o servidor não valida o tipo. (RN-29) 🟡
  - Dada a remoção de um anexo, então ela é recusada se o pedido está `respondido`; apaga o arquivo e a linha; anexo inexistente ou de outro pedido devolve `ok: true`. (RN-31) 🟢
  - 🟡 O upload aceita pedido em `rascunho` (RN-30); a remoção não confere expiração (RN-06); falha no `DELETE` do Storage não é conferida e deixa o arquivo (RN-32).

### US-08 — Enviar as respostas
**Como** cliente, **quero** enviar o formulário preenchido, **para** o vendedor receber meus dados.
- Critérios de aceite:
  - Dado o envio, então as respostas são gravadas, o status vira `respondido`, grava `respondido_at` e o evento `respondido`. (RN-08) 🟢
  - Dado um pedido já `respondido`, então o envio é recusado: "Este formulário já foi respondido…". (RN-08) 🟢
  - 🔴 O servidor **não valida o conteúdo** das respostas: qualquer objeto com o token vale; as regras de obrigatoriedade existem só na tela (RN-09).

## Épico 3 — O vendedor acompanha, reabre e baixa o resultado

### US-09 — Acompanhar os pedidos
**Como** vendedor, **quero** ver todos os pedidos e filtrar por status, **para** saber quem já respondeu.
- Critérios de aceite:
  - Dada a lista interna, então vejo número, cliente, telefone, status, criação e expiração, e filtro por status no cliente (todos os pedidos são carregados). (RN-39) 🟢
  - Dado o detalhe, então vejo a linha do tempo da auditoria, as respostas por seção e os anexos por seção, com link assinado de 3600 s. (RN-40) 🟢
  - 🟡 Seções fora de `COMANDO_SECOES` e respostas de chave desconhecida não aparecem no detalhe (RN-40).

### US-10 — Reabrir um pedido respondido
**Como** vendedor, **quero** reabrir um formulário já respondido, **para** o cliente corrigir algo.
- Critérios de aceite:
  - Dado o status `respondido`, então "Reabrir" aparece; ele volta o pedido a `enviado`, grava `reaberto_at` e `reaberto_by`, renova `expires_at` (+7 dias) e grava o evento `reaberto`. (RN-10) 🟢
  - Dada a reabertura, então as respostas anteriores são mantidas e o formulário as abre preenchidas. (RN-10) 🟢
  - 🟡 Depois da reabertura, a primeira nova abertura muda o pedido de novo para `visualizado`, com novo evento (RN-12).

### US-11 — Baixar o PDF do pedido
**Como** vendedor, **quero** baixar um PDF com as respostas, **para** anexar à proposta ou à engenharia.
- Critérios de aceite:
  - Dado o status `respondido`, então "Baixar PDF" aparece. (RN-37) 🟢
  - Dado o PDF, então traz o cabeçalho do cliente, as seções com os campos preenchidos, os anexos e as imagens por URL assinada de 300 s; arquivos que não são imagem aparecem só pelo nome. (RN-37) 🟢
  - 🟡 Os rótulos são humanizados de forma simples: `qtdParadas` vira "Qtdparadas" e valores como `sim`, `nao`, `gearless` saem crus (RN-38).

## Épico 4 — Segurança e limites do M7

### US-12 — Entender o que está aberto
**Como** responsável pelo sistema, **quero** conhecer os pontos abertos do M7, **para** decidir o que endurecer.
- Critérios de aceite (registro do comportamento atual):
  - A função que envia WhatsApp (`enviarWhatsAppComando`) aceita qualquer telefone e texto sem login e usa o número da empresa. 🔴 (lacuna 1; ver `openapi/server-functions.yaml`)
  - Qualquer usuário autenticado lê e apaga todos os pedidos de todos os vendedores, e qualquer perfil autenticado abre `/comando`. 🔴 (lacunas 2 e 3)
  - A ação de excluir pedido existe no código, mas nenhuma tela a chama. 🟢 (RN-13)
  - O PDF interpola valores do cliente sem escape; falta confirmar em teste. 🟡 (lacuna 5)
  - O link do formulário fora do navegador cai num domínio padrão da Hostinger; confirmar o domínio atual. 🟡 (lacuna 10)
  - Não há teste automatizado do M7. 🟡 (lacuna 14)

## Lacunas deste fluxo

1. 🔴 Envio de WhatsApp sem sessão e com destinatário livre (lacuna 1 da unit).
2. 🔴 Sem controle de papel nem de dono em `/comando` e nos pedidos (lacunas 2 e 3).
3. 🔴 Respostas sem validação no servidor; envio final revalida só a última etapa (RN-09, RN-26).
4. 🔴 Sem rascunho para o cliente em um formulário longo (RN-25).
5. 🔴 O pedido M7 não se liga a nenhuma requisição (`requisition_id` sem uso, lacuna 8).
6. 🟡 Reenviar não renova o prazo; o pedido é marcado `enviado` antes do envio do WhatsApp (RN-05, RN-36).
7. 🟡 A unit não leu o JSX das etapas 2 a 8 (`pedido-comando.$token.tsx`, linhas 840 a 1582) nem o fim de `pdf-template.ts` (lacuna 15); campos e textos de ajuda dessas telas podem faltar nestas histórias.
8. 🟡 Escrevi as histórias a partir do `requirements.md`; não reli o código.
