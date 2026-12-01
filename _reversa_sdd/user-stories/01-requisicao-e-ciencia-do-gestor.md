# Fluxo 1 — Criar a requisição (M1 a M6) e dar ciência do gestor

> User stories derivadas das specs das units `requisicoes-m1-produtos` a `requisicoes-m6-locacao` e `gestor-departamento` (`requirements.md`, regras `RN-xx`) e de `flowcharts/ciclo-requisicao.md`.
> Papéis: **Solicitante** (qualquer usuário logado), **Gestor** (gestor do departamento ou aprovador designado) e **Admin**.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. As referências `RN-xx` apontam para o `requirements.md` da unit citada.
> Fora deste fluxo: cotação, aprovação, compra e recebimento (arquivos seguintes); o Quadro de Comando (M7) tem fluxo próprio.

## Visão do fluxo

Toda requisição M1 a M6 nasce com `status = GESTOR` e um número de ticket gerado pelo banco (ex.: `M1-000000`). Ela só segue para a cotação (`ABERTO`) depois que o gestor dá ciência; se ele reprovar, vira `REJEITADO`. 🟢

```
Solicitante preenche o assistente → GESTOR → Gestor decide → ABERTO (segue para a cotação)
                                                           ↘ REJEITADO
```

## Épico 1 — Requisição de produtos (M1)

### US-01.1 — Pedir produtos de estoque
**Como** solicitante, **quero** pedir produtos que constam no estoque do Omie, **para** repor o que a empresa usa.
- Critérios de aceite:
  - Dado um item do tipo `estoque`, quando informo o código, então ele só entra na lista se o código foi validado no Omie e a posição de estoque foi obtida (`stock_snapshot`). (M1 RN-05) 🟢
  - Dado um item de estoque, quando peço uma quantidade acima do estoque, então o sistema **não trava** a quantidade (o estoque mínimo é piso, não teto). (M1 RN-06) 🟢
  - Dado que dupliquei um item, quando vou enviar, então preciso revalidar o código, porque o "Duplicar" zera o `stock_snapshot`. (M1 RN-07) 🟢
  - Dado um item sem o código validado, quando tento enviar, então o envio é recusado. (M1 RN-07) 🟢

### US-01.2 — Pedir produtos para revenda
**Como** solicitante, **quero** informar o pedido de venda que originou a compra, **para** que o comprador saiba para quem é a mercadoria.
- Critérios de aceite:
  - Dado o tipo `revenda`, quando não informo ou não verifico o número do pedido de venda no Omie, então não consigo enviar. (M1 RN-08) 🟢
  - Dado um pedido verificado, quando envio, então o número e o vendedor ficam gravados na requisição. (M1 RN-08) 🟢

### US-01.3 — Descrever itens e justificar
**Como** solicitante, **quero** descrever cada item e justificar o pedido, **para** que o gestor e o cotador entendam a necessidade.
- Critérios de aceite:
  - Dado um item, quando o nome está vazio, a quantidade é zero ou a descrição tem menos de 5 caracteres, então não consigo avançar. (M1 RN-09, RN-10, RN-11) 🟢
  - Dada a justificativa com menos de 10 ou mais de 500 caracteres, então o envio é recusado. (M1 RN-12) 🟢
  - Dado o passo 2, quando falta data limite, local de entrega ou urgência (`LOW`, `MEDIUM`, `HIGH`, `URGENT`), então não consigo avançar. (M1 RN-13) 🟢
  - Dado que há um item em edição aberto, quando clico em avançar, então o sistema não deixa. (M1 RN-14) 🟢
  - Dada uma foto cujo envio falhou, então o pedido segue sem a foto, sem mensagem de erro. (M1 RN-16) 🟢

### US-01.4 — Título automático
**Como** solicitante, **quero** que o título seja montado por mim sem digitar, **para** ganhar tempo.
- Dado um item, o título é o nome do produto; dado mais de um, vira "N itens — primeiro e outros". (M1 RN-03) 🟢

## Épico 2 — Requisição de viagem (M2)

### US-02.1 — Pedir uma viagem
**Como** solicitante, **quero** informar origem, destino, datas e meio de transporte, **para** o setor organizar a viagem.
- Critérios de aceite:
  - Dado o passo de roteiro, quando falta origem, destino, partida, retorno ou meio de transporte (`AVIAO`, `CARRO_EMPRESA`, `CARRO_PROPRIO`, `ONIBUS`), então não consigo avançar. (M2 RN-08, RN-10) 🟢
  - Dado um retorno anterior à partida, então o sistema recusa. (M2 RN-09) 🟢
  - Dada uma viagem de ida e volta no mesmo dia, então ela é aceita. (M2 RN-04) 🟢
  - Dado o transporte `AVIAO`, então posso informar classe, horário e bagagem; com outro meio esses campos não são gravados. (M2 RN-11) 🟢
  - Dado que preciso de hotel ou carro local, quando informo noites ou dias, então devem ser inteiros maiores que zero. (M2 RN-12) 🟢
  - Dado o objetivo da viagem, então escolho ao menos um entre obra, curso, visita ao cliente, workshop e evento/feira. (M2 RN-14) 🟢

### US-02.2 — Cadastrar os viajantes
**Como** solicitante, **quero** cadastrar cada viajante com documento e foto, **para** a compra de passagens e reservas.
- Critérios de aceite:
  - Dado um viajante, quando o nome tem menos de duas palavras, falta o número do documento (`CPF`, `RG` ou `CNH`) ou falta a foto do documento, então não consigo avançar do passo 1. (M2 RN-06, RN-07) 🟢
  - 🔴 A exigência da foto vale só ao clicar em "Próximo" no passo 1; o envio final não a confere de novo (M2 RN-06a). Validar com o negócio se é intencional.

### US-02.3 — Urgência calculada e justificativa
**Como** solicitante, **quero** que o sistema defina a urgência da viagem pelo prazo, **para** não escolher errado.
- Critérios de aceite:
  - Dada uma partida com menos de 5 dias de antecedência, então a urgência é `URGENT` e preciso escrever uma justificativa de urgência de 50 a 500 caracteres. (M2 RN-02, RN-05) 🟢
  - Dada uma antecedência adequada e duração acima de 7 dias, então a urgência é `HIGH`; senão `MEDIUM`. `LOW` não é gerado. (M2 RN-02) 🟢
  - Dado que a viagem é urgente, então o gestor é avisado como urgente (`GESTOR_URGENT` no VP Click). 🟢 (único módulo que o faz)

## Épico 3 — Requisição de serviço (M3)

### US-03.1 — Pedir um serviço contratado
**Como** solicitante, **quero** descrever o serviço, o escopo e os marcos de pagamento, **para** o comprador cotar com prestadores.
- Critérios de aceite:
  - Dado o serviço, quando o nome tem menos de 5 caracteres, a descrição menos de 20 ou o escopo menos de 10, então não consigo avançar. (M3 RN-03, RN-05, RN-06) 🟢
  - Dado o tipo de serviço, então escolho entre consultoria, manutenção, projeto, auditoria, limpeza, TI, jurídico e outro. (M3 RN-04) 🟢
  - Dados os marcos de pagamento (de 1 a 5), quando uma descrição está vazia ou a soma dos percentuais não é exatamente 100, então não consigo avançar. (M3 RN-08, RN-09) 🟢
  - 🟡 Um marco de 150% e outro de −50% somam 100 e passam: não há validação por marco (M3 RN-10).
  - Dado o prazo desejado, então ele é obrigatório e o calendário bloqueia datas até hoje mais 3 dias (limite só de interface). (M3 RN-13) 🟢
  - Dada a urgência, então eu a escolho; não há aviso urgente ao gestor em M3, mesmo com `URGENT`. (M3 RN-02) 🟢

## Épico 4 — Requisição de manutenção (M4)

### US-04.1 — Pedir manutenção de equipamento
**Como** solicitante, **quero** registrar o equipamento e o problema, **para** a manutenção ser contratada ou comprada.
- Critérios de aceite:
  - Dado o equipamento, quando o nome tem menos de 3 caracteres ou falta o setor/linha, então não consigo avançar. (M4 RN-08, RN-09) 🟢
  - Dado o tipo de manutenção, então escolho `CORRETIVA`, `PREVENTIVA` ou `PREDITIVA`. (M4 RN-11) 🟢
  - Dada a descrição do problema com menos de 20 caracteres, então o passo é recusado. (M4 RN-12) 🟢
  - Dado que marco "Máquina parada?", então a urgência sobe para `URGENT`; ao desmarcar ela não volta ao valor anterior. (M4 RN-04, RN-05) 🟢
  - 🟡 Depois de marcar "Máquina parada?", posso baixar a urgência manualmente, mesmo com o aviso na tela (M4 RN-06).
  - Dado o título gravado, então inclui a TAG, mas o título nas notificações não (M4 RN-14, RN-15). 🟢

## Épico 5 — Requisição de frete (M5)

### US-05.1 — Pedir um frete
**Como** solicitante, **quero** informar origem, destino, carga e quem recebe, **para** a logística contratar o transporte.
- Critérios de aceite:
  - Dados origem, destino, cliente/projeto e tipo de veículo, quando algum falta, então não consigo avançar. (M5 RN-02 a RN-04) 🟢
  - Dada a pergunta "É para atender uma obra?", quando respondo `sim`, então o número da obra é obrigatório; com `nao` ele é gravado vazio. (M5 RN-05) 🟢
  - Dada a descrição da carga com menos de 10 caracteres ou sem tipo de carga, então a etapa é recusada. (M5 RN-07, RN-08) 🟢
  - Dado o recebedor, então nome e telefone são obrigatórios; o telefone não é validado no formato. (M5 RN-12) 🟢

### US-05.2 — Frete de elevador
**Como** solicitante, **quero** listar os elevadores transportados, **para** o transportador dimensionar o veículo.
- Critérios de aceite:
  - Dado o tipo de carga `ELEVADOR`, quando a lista está vazia, então não consigo avançar. (M5 RN-09) 🟢
  - Dado cada elevador, então capacidade (kg) e número de paradas são obrigatórios; os demais campos são opcionais. (M5 RN-10) 🟢
  - 🟡 Trocar o tipo de carga depois de listar elevadores mantém a lista, que continua sendo validada e gravada (M5 RN-11).

### US-05.3 — Ver o seguro estimado
**Como** solicitante, **quero** ver uma estimativa de seguro pelo valor declarado, **para** ter ideia do custo.
- Dado o valor declarado, o seguro estimado é 0,5% dele, só informativo e sem virar linha de custo. (M5 RN-14) 🟢

## Épico 6 — Requisição de locação de equipamento (M6)

### US-06.1 — Alugar equipamentos
**Como** solicitante, **quero** escolher uma ou mais categorias de equipamento e o período, **para** a locação ser cotada.
- Critérios de aceite:
  - Dado o equipamento, então escolho ao menos uma categoria e informo uma quantidade maior que zero, válida para o conjunto. (M6 RN-02, RN-03) 🟢
  - Dado o período, então início e término são obrigatórios, o término não pode ser anterior ao início, e o início vira a data desejada. (M6 RN-14, RN-15) 🟢
  - Dado início e término no mesmo dia, então a locação conta 0 dia. (M6 RN-16) 🟢
  - Dada a pergunta "É para atender uma obra?", então valem as mesmas regras do frete. (M6 RN-05) 🟢

### US-06.2 — Segurança para equipamentos que exigem ART
**Como** solicitante, **quero** informar a situação da ART e a norma do cliente quando o equipamento exige, **para** a locadora cumprir a segurança.
- Critérios de aceite:
  - Dada uma categoria como guindaste, plataforma, andaime, escavadeira ou caminhão munck, então a seção de segurança aparece e o pedido é marcado como "precisa de ART". (M6 RN-08) 🟢
  - Dada a situação da ART, então escolho `EMITIR`, `TEMOS` ou `NAO_SEI`; o padrão é `EMITIR`. (M6 RN-10) 🟢
  - Dada a norma do cliente, então anexo `.pdf`, `.doc`, `.docx` ou imagem, sem limite de tamanho; falha no envio não bloqueia o pedido. (M6 RN-12) 🟢
  - 🟡 Se eu trocar a categoria depois de anexar, o arquivo sobe e fica no bucket sem ficar ligado ao pedido (M6 RN-13).

## Épico 7 — Ciência do gestor

### US-07.1 — Ver a minha fila de ciência
**Como** gestor, **quero** ver as requisições do meu departamento aguardando ciência, **para** liberar o que está certo.
- Critérios de aceite:
  - Dada uma requisição em `GESTOR` cujo aprovador designado sou eu, ou sem aprovador designado e de um departamento que gerencio, então ela aparece na minha fila, da mais antiga para a mais nova. (GD RN-10) 🟢
  - Dada uma requisição com aprovador designado, então o gestor do departamento **não** a vê: só o designado e o admin. (GD RN-02) 🟢
  - Dada uma requisição de produtos, então vejo código, nome e quantidade de cada item; preço e fornecedor não aparecem. (GD RN-12) 🟢
  - Dado que abri o link do WhatsApp (`?req=`), então a tela abre direto o diálogo de ciência daquela requisição. (GD RN-14) 🟢
  - 🟡 Erro de carga da fila não é tratado: a seção simplesmente não aparece (GD RN-13).

### US-07.2 — Dar ciência
**Como** gestor, **quero** aprovar a requisição do meu departamento, **para** ela seguir para a cotação.
- Critérios de aceite:
  - Dada uma requisição em `GESTOR` em que posso decidir, quando dou ciência (observação opcional de até 500 caracteres), então o status vira `ABERTO` e a auditoria registra `GESTOR_APPROVED`. (GD RN-18, RN-19) 🟢
  - Dada a decisão, então o solicitante e os cotadores são avisados por WhatsApp e o VP Click recebe `GESTOR_APPROVED`; falha no aviso só vai ao console. (GD RN-20) 🟢
  - Dada uma requisição que já não está em `GESTOR`, então a decisão é recusada ("não está mais aguardando ciência do gestor"). (GD RN-03) 🟢
  - 🔴 Nada impede decidir a própria requisição (GD RN-05) e as duas gravações não são transacionais (GD RN-25).

### US-07.3 — Reprovar com justificativa
**Como** gestor, **quero** reprovar uma requisição explicando o motivo, **para** o solicitante entender.
- Critérios de aceite:
  - Dada a reprovação, quando a justificativa está em branco, então a tela recusa; o servidor exige de 1 a 500 caracteres. (GD RN-21) 🟢
  - Dada a reprovação, então o status vira `REJEITADO`, a auditoria registra `GESTOR_REJECTED` e o solicitante é avisado por WhatsApp com o motivo. (GD RN-22, RN-23) 🟢
  - Dada uma requisição reprovada pelo gestor, então ela **não** volta pela edição do solicitante. (GD RN-24) 🟢

### US-07.4 — Admin acompanha o que falta
**Como** admin, **quero** ver todas as requisições aguardando ciência e quem falta decidir, **para** destravar o que está parado.
- Critérios de aceite:
  - Dado o papel `admin` (verificado no servidor), então vejo todas as requisições em `GESTOR` com o nome de quem falta decidir. (GD RN-15, RN-16) 🟢
  - Dado que sou admin, então posso aprovar e reprovar por essa lista como um gestor. (GD RN-17) 🟢

## Lacunas deste fluxo

1. 🔴 Foto de documento do viajante só é exigida ao avançar o passo 1 (M2 RN-06a).
2. 🔴 Decidir a própria requisição não é bloqueado, e a decisão do gestor não é transacional (GD RN-05, RN-25).
3. 🟡 Várias regras de interface sem checagem no servidor (limites de marco, antecedência de M3, tamanho de arquivos).
4. 🟡 Só M2 aciona o aviso urgente ao gestor; M3 e M4 não, mesmo com `URGENT`. Confirmar se é intencional.
5. 🟡 O tipo `estoque`, os campos de M2 e o `GESTOR_URGENT` em `trips.tsx` foram confirmados nas specs e por busca; não reli cada rota para esta história.
