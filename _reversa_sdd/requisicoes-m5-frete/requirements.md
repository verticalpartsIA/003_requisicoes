# requisicoes-m5-frete

> Spec `requirements.md` da unit **M5 — Frete**.
> Fonte principal: `src/routes/freight.tsx` (1781 linhas, lido por inteiro). Consumo: `src/lib/m5-freight-summary.ts` (140 linhas, lido por inteiro) e o bloco M5 de `src/features/pdf/template.ts` (lido nos trechos `:269-410` e `:668-760`). Edição: `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M5 é o módulo em que o colaborador pede **transporte de carga**, com ou sem **locação de Munck** (guindaste) e equipamento de apoio à descarga. Informa rota, carga, serviços necessários e datas de coleta e descarga. Vira uma `requisitions` com `module = 'M5'`, status inicial `GESTOR`, e segue o fluxo V2–V5. 🟢

É o módulo **mais extenso** do grupo: 4 passos, cerca de 45 campos em `module_data`, até duas famílias de fotos e uma lista de elevadores. É também o único dos quatro primeiros cujos dados chegam às telas de Cotação, Aprovação e Compra por um resumo próprio. 🟢

## Responsabilidades

- Wizard em 4 passos: **Rota → Carga → Serviços → Prazo**. 🟢 (`freight.tsx:142-147`)
- Coletar origem, destino, tipo de veículo, cliente/projeto, encarregado e dados da obra. 🟢
- Descrever a carga: tipo, peso, dimensões, valor declarado, fragilidade, recebedor, local e fotos de descarga, fotos da carga. 🟢
- Cadastrar **vários elevadores** quando a carga é do tipo Elevador. 🟢
- Escolher os serviços (Transporte e/ou Munck) e o equipamento adicional (paleteira, cinta, ganchos, ajudante, outros). 🟢
- Estimar o **seguro** (0,5% do valor declarado) e gravá-lo. 🟢
- Gravar `module_data` em `requisitions` e o evento `REQUISITION_CREATED` em `audit_logs`, a partir da própria rota. 🟢
- Enviar fotos ao bucket `travel-docs` (pasta `m5/<user-id>/`). 🟢
- Permitir **editar** um ticket reaberto e **duplicar** um existente. 🟢
- Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`). 🟢
- Persistir rascunho do wizard em `sessionStorage` (`vpreq_m5`), sem os arquivos. 🟢

## Regras de Negócio

### Rota (passo 1)

- **RN-01** — Toda requisição M5 nasce com `status = 'GESTOR'`. 🟢 (`:859`)
- **RN-02** — Origem e destino são obrigatórios (texto não vazio após `trim`); sem `maxLength`. 🟢 (`:620-627`)
- **RN-03** — Cliente/Projeto é obrigatório (`trim`). O Encarregado do Serviço é opcional. 🟢 (`:628`, `:976-986`)
- **RN-04** — Tipo de veículo obrigatório: `TRUCK`, `VAN`, `FLATBED`, `CONTAINER`, `BAU`, `CARRETA` ou `OTHER`. 🟢 (`:57-65`, `:632`)
- **RN-05** — "É para atender uma obra?" é obrigatório (`sim`/`nao`). Com `sim`, o número da obra é obrigatório. Com `nao`, `project_number` é gravado como `null`, mesmo que tenha sido digitado antes. 🟢 (`:636-643`, `:784`)
- **RN-06** — `is_construction_site` é gravado como booleano. Ao carregar um ticket antigo sem o campo, vale `true` se houver `project_number`. 🟢 (`:389-392`)

### Carga (passo 2)

- **RN-07** — Descrição da carga: obrigatória, de 10 a 500 caracteres (o máximo é `maxLength` HTML). 🟢 (`:646`, `:1068`)
- **RN-08** — Tipo de carga obrigatório: `ELEVADOR`, `EQUIPAMENTO`, `MATERIAL_CONSTRUCAO` ou `OUTRO`. 🟢 (`:67-72`, `:650`)
- **RN-09** — Com `ELEVADOR`, é preciso ao menos um elevador. 🟢 (`:654`)
- **RN-10** — **Todo** elevador da lista exige capacidade (kg) e número de paradas. Os demais campos (modelo, passageiros, caixas, peso total, volume, casa de máquinas) são opcionais. 🟢 (`:658-663`)
- **RN-11** — A validação de RN-10 corre sobre a lista **mesmo que o tipo de carga já não seja `ELEVADOR`**; e a lista também é **gravada** nesse caso. Quem cadastrou elevadores e depois trocou o tipo continua com a lista invisível, validada e enviada. 🟢 (`:658`, `:788`, lista renderizada só com `cargoType === "ELEVADOR"` em `:1089`)
- **RN-12** — Recebedor: nome e telefone obrigatórios (`trim`); o telefone não tem máscara nem validação de formato. 🟢 (`:664-671`)
- **RN-13** — Peso, altura, comprimento, dimensões, valor declarado, local de descarregamento e fragilidade são opcionais. `dimensions` é gravado como `""` quando vazio (não `null`). 🟢 (`:800-805`)
- **RN-14** — Seguro estimado: `insurance_cost = valor declarado × 0,005` (`INSURANCE_RATE`), exibido ao usuário e gravado como `null` se for zero. É uma estimativa informativa; não vira linha de custo. 🟢 (`:149`, `:266-269`, `:806`)
- **RN-15** — Duas famílias de fotos, ambas opcionais e no bucket `travel-docs`:
  - **foto do local de descarga**: uma imagem, com descrição; gravada em `cargo_photo_path` e `cargo_photo_description`. Apesar do nome do campo, é a foto do **local**, não da carga. 🟢 (`:727-736`, `:1284-1347`)
  - **fotos da carga**: várias imagens; gravadas em `cargo_photos_paths`. 🟢 (`:738-755`, `:1349-1402`)
- **RN-16** — Falha no envio de uma foto só gera `console.warn`; o ticket é criado **sem** a foto e o usuário vê sucesso. 🟢 (`:734`, `:745-748`)
- **RN-17** — O texto "máx. 5 MB" aparece na tela, mas o código **não** valida tamanho nem tipo além de `accept="image/*"`. 🟢 (`:1334`)

### Serviços (passo 3)

- **RN-18** — É obrigatório marcar ao menos um serviço: Transporte e/ou Locação de Munck. O Transporte já nasce ligado. 🟢 (`:217`, `:674`)
- **RN-19** — Com Munck ligado: quantidade e tamanho são obrigatórios. Tamanho `OUTRO` abre um campo de texto livre (`munck_size_other`), que **não** é obrigatório. 🟢 (`:678-685`, `:1517-1523`)
- **RN-20** — Capacidade e comprimento do veículo são opcionais; o tipo de veículo `OTHER` abre o campo "Especifique", também opcional. 🟢 (`:1441-1452`)
- **RN-21** — Equipamento adicional: cada um dos 6 tipos é marcado por caixa; quantidade e especificação são opcionais. Só os marcados são gravados, com `label` e `type`. 🟢 (`:757-766`)
- **RN-22** — Vários campos de serviço são gravados **sem olhar o interruptor que os abre**: `vehicle_capacity_ton`, `vehicle_length_m`, `service_location_address`, `munck_boom_length_m` e `munck_usage_hours` saem com o valor digitado mesmo que Transporte ou Munck tenha sido desligado depois. Já `munck_quantity`, `munck_size` e `munck_size_other` só saem com o Munck ligado, e `vehicle_other_spec` só com veículo `OTHER`. 🟢 (`:808-817`)

### Prazo (passo 4)

- **RN-23** — Data de coleta e data de descarga são obrigatórias. A data de coleta vira `desired_date`; a de descarga vai em `module_data.unloading_date`. 🟢 (`:688-695`, `:792`, `:853`)
- **RN-24** — O calendário de coleta bloqueia datas anteriores a hoje; o de descarga bloqueia datas anteriores à coleta (ou a hoje, se não houver coleta). Nada disso é revalidado no envio. 🟢 (`:1614`, `:1651`)
- **RN-25** — Se a data de descarga estiver a **menos de 7 dias** (`MIN_LEAD_DAYS`), aparece um aviso âmbar no passo e um `toast.warning` ao enviar. O aviso **não bloqueia**. 🟢 (`:150`, `:720-724`, `:1658-1664`)
- **RN-26** — Horário do serviço, horário permitido e restrição de acesso são texto livre, opcionais, sem formato. 🟢 (`:793-795`)
- **RN-27** — "Precisa avisar a Prefeitura?" é um booleano (`needs_city_hall_authorization`), sem consequência além de constar nos dados. 🟢 (`:796`)
- **RN-28** — A urgência é **escolhida** entre `LOW`, `MEDIUM`, `HIGH` e `URGENT`, e é obrigatória. Não há escalonamento `GESTOR_URGENT`. 🟢 (`:696`, `:887-904`)
- **RN-29** — Justificativa: obrigatória, de 10 a 500 caracteres. 🟢 (`:700`, `:1745`)

### Gravação, edição e duplicação

- **RN-30** — Título: `"Frete <origem> → <destino>"`, o mesmo na criação, na edição e nas notificações. 🟢 (`:849`, `:824`, `:891`)
- **RN-31** — A `description` da requisição recebe a descrição da carga. 🟢 (`:850`)
- **RN-32** — Falha ao gravar `audit_logs` só gera `console.warn`. Se a busca do ticket recém-criado não achar nada, **a auditoria é pulada** e o toast mostra ticket vazio. 🟢 (`:874-884`)
- **RN-33** — Duplicar copia todos os campos, **exceto** as datas e as fotos (nem a de descarga nem as da carga); mostra `toast.info` com o ticket de origem. Há comentário explicando as duas exceções. 🟢 (`:378-385`, `:455-460`)
- **RN-34** — Editar usa `updateRequisition` (servidor): incrementa `edition`, regra de reabertura para `ABERTO` (ver unit M1, RN-17). Fotos já enviadas são mantidas e novas são somadas; **não há como remover** uma foto antiga na tela. 🟢 (`:382-385`, `:727`, `:752-755`, `:1392-1399`)
- **RN-35** — Na edição, o título, a descrição, a justificativa, a urgência, a data de coleta e o `module_data` inteiro são reenviados. 🟢 (`:821-831`)
- **RN-36** — Ticket sem `elevator_items`, `additional_equipment` ou outros campos novos continua carregável: cada leitura tem valor padrão. 🟢 (`:398`, `:433-434`)

### Consumo dos dados por outras telas

- **RN-37** — `getM5SummaryItems` monta um resumo legível para as telas de **Cotação**, **Aprovação** e **Compra**. Mostra: cliente/projeto, rota, veículo, tipo de carga, elevadores (modelo, capacidade, paradas), transporte, Munck, equipamento adicional e peso. **Não** mostra: valor declarado, seguro, fragilidade, recebedor, datas, horários, restrições, prefeitura, fotos nem justificativa de dados. 🟢 (`m5-freight-summary.ts:44-138`)
- **RN-38** — O PDF tem bloco **dedicado** de M5, com mais campos que o resumo (inclui Prefeitura, Munck detalhado e equipamento adicional). 🟢 (`template.ts:269-410`, `:668-760`)
- **RN-39** — `additional_equipment` **é** gravado em `module_data` (`freight.tsx:818`). O `code-analysis.md` registrava o contrário (L7, "campo que não aparece na lista"); esse registro está **desatualizado** e deve ser corrigido. 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Informar rota, cliente, veículo e obra (passo 1) | Must | RN-02 a RN-06 |
| RF-02 | Descrever carga, recebedor e valores (passo 2) | Must | RN-07 a RN-14 |
| RF-03 | Cadastrar elevadores quando a carga é Elevador | Must | RN-09 a RN-11 |
| RF-04 | Anexar foto do local de descarga e fotos da carga | Could | RN-15 a RN-17 |
| RF-05 | Escolher transporte e/ou Munck e equipamento adicional (passo 3) | Must | RN-18 a RN-22 |
| RF-06 | Informar datas, restrições e prefeitura (passo 4) | Must | RN-23 a RN-27 |
| RF-07 | Escolher urgência e justificativa | Must | RN-28 e RN-29 |
| RF-08 | Estimar e gravar o seguro | Should | RN-14 |
| RF-09 | Criar a requisição M5 com status `GESTOR` e `desired_date` = coleta | Must | Linha em `requisitions`, `module = M5` |
| RF-10 | Gravar `REQUISITION_CREATED` em `audit_logs` | Must | Evento com `new_status = GESTOR` e `details { module: M5, urgency }` |
| RF-11 | Notificar VP Click `V1` e WhatsApp `LIDER_CIENCIA` | Should | Falha de notificação não desfaz a criação |
| RF-12 | Editar ticket reaberto com ordinal da edição | Must | `edition` sobe; vai para `/logs` |
| RF-13 | Duplicar ticket sem datas e sem fotos | Should | RN-33 |
| RF-14 | Salvar e restaurar rascunho (sem arquivos) | Could | Reabrir restaura passo e campos |
| RF-15 | Listar as últimas 20 requisições M5 | Must | `loadTickets` ordenado por criação |
| RF-16 | Exibir o resumo M5 na Cotação, Aprovação e Compra | Must | RN-37 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS) | `freight.tsx:847` | 🟢 |
| Segurança | A **edição** usa server function com service-role e sem token de sessão (igual M1 a M4) | `api.ts:12-27` | 🔴 |
| Integridade | `INSERT` e `SELECT` do ticket separados (comentário: "para não acionar policy de SELECT durante INSERT"), sem transação | `freight.tsx:864` | 🟢 |
| Integridade | Fotos enviadas **antes** do `INSERT`; se o `INSERT` falhar, os arquivos ficam órfãos no bucket | `:727-755`, `:847` | 🟡 |
| Resiliência | Notificações fire-and-forget (`.catch(console.warn)`) | `:887-904` | 🟢 |
| Resiliência | Falha de upload é silenciosa (RN-16) | `:734`, `:745` | 🟢 |
| Performance | Fotos da carga sobem em paralelo (`Promise.all`) | `:738` | 🟢 |
| Usabilidade | Rascunho em `sessionStorage`; erro por campo (`stepAttempted`); aviso de prazo | `:291-347`, `:466-562` | 🟢 |
| Privacidade | Fotos de local e carga ficam em `travel-docs`, o mesmo bucket dos documentos de viagem de M2 | `:731`, `:742` | 🟡 |

> Inferido a partir do código. Validar com a equipe de logística e de compras.

## Critérios de Aceitação

```gherkin
Cenário: Criar requisição de frete com transporte
  Dado cliente "VIP Gails", origem "São Paulo, SP" e destino "Curitiba, PR"
  E veículo "Caminhão Truck" e "É para atender uma obra?" igual a "Não"
  E descrição da carga com 10+ caracteres, tipo "Equipamento", recebedor com nome e telefone
  E Transporte ligado, data de coleta e de descarga, urgência "Média" e justificativa com 10+ caracteres
  Quando o usuário envia
  Então é criada uma requisição M5 com status "GESTOR"
  E o título é "Frete São Paulo, SP → Curitiba, PR"
  E a data desejada é a data de coleta
  E é gravado o evento REQUISITION_CREATED

Cenário: Obra exige número
  Dado "É para atender uma obra?" igual a "Sim" e número da obra em branco
  Quando o usuário tenta avançar do passo "Rota"
  Então vê "Informe o número da obra."

Cenário: Carga de elevador exige elevador completo
  Dado tipo de carga "Elevador" e nenhum elevador adicionado
  Quando o usuário tenta avançar
  Então vê "Adicione ao menos um elevador com suas características."
  E, com um elevador sem número de paradas, vê "Informe capacidade e número de paradas de cada elevador."

Cenário: Elevador esquecido depois de trocar o tipo
  Dado um elevador sem capacidade cadastrado e o tipo de carga trocado para "Equipamento"
  Quando o usuário tenta avançar do passo "Carga"
  Então vê "Informe capacidade e número de paradas de cada elevador." sem lista visível (comportamento atual, ver RN-11)

Cenário: Nenhum serviço escolhido
  Dado Transporte desligado e Munck desligado
  Quando o usuário tenta avançar do passo "Serviços"
  Então vê "Selecione ao menos um serviço: Transporte e/ou Locação de Munck."

Cenário: Munck exige quantidade e tamanho
  Dado Munck ligado sem quantidade
  Quando o usuário avança
  Então vê "Informe a quantidade de Munck necessária."
  E, sem tamanho, vê "Selecione o tamanho do Munck."

Cenário: Prazo curto só avisa
  Dado data de descarga daqui a 3 dias
  Quando o usuário envia
  Então vê um aviso sobre o prazo recomendado de 7 dias
  E a requisição é criada normalmente

Cenário: Seguro estimado
  Dado valor declarado de R$ 50.000
  Quando o usuário preenche o passo "Carga"
  Então vê "Seguro estimado (0,5%): R$ 250,00"
  E insurance_cost = 250 é gravado

Cenário: Foto que falha no envio
  Dado uma foto do local e falha no upload
  Quando o usuário envia
  Então a requisição é criada sem a foto e o usuário vê sucesso (comportamento atual, ver RN-16)

Cenário: Duplicar frete
  Dado um ticket M5 existente com datas e fotos
  Quando o usuário duplica
  Então os campos são copiados, as datas ficam em branco e as fotos não são herdadas
  E o título do diálogo mostra o ticket de origem

Cenário: Editar frete
  Dado um ticket M5 reaberto com fotos
  Quando o usuário edita e envia
  Então as fotos antigas são mantidas, as novas são somadas e "edition" sobe

Cenário: Cotação enxerga o frete
  Dado um ticket M5 com Munck e equipamento adicional
  Quando o cotador abre o ticket
  Então vê "Locação de Munck" e "Equipamento Adicional" no resumo
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar M5 `GESTOR` | Must | Entrada do fluxo de frete |
| Rota, carga, recebedor, serviços, datas, urgência e justificativa | Must | Campos obrigatórios |
| Lista de elevadores | Must | Obrigatória quando a carga é Elevador |
| `REQUISITION_CREATED` | Must | Rastro do ciclo (ver ressalva sobre gravação no cliente) |
| Edição de ticket reaberto | Must | Único caminho de reenvio após devolução |
| Resumo M5 em Cotação, Aprovação e Compra | Must | Sem ele, quem cota não vê Munck nem equipamento (comentário em `m5-freight-summary.ts:1-5`) |
| Seguro estimado | Should | Informativo |
| Duplicar | Should | Atalho |
| Notificações | Should | Não bloqueiam |
| Aviso de prazo de 7 dias | Should | Só orienta |
| Fotos | Could | Opcionais e sem garantia de envio |
| Rascunho | Could | Conveniência |

> Prioridade inferida por posição na cadeia e pelas regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Prazo de 7 dias:** deve bloquear em vez de só avisar? O aviso também aparece (como toast) em edições. Intencional?
2. **Datas inconsistentes:** a descarga só é limitada pelo calendário. Mudar a coleta para depois da descarga já escolhida passa sem erro. Revalidar no envio?
3. **Valor declarado e seguro:** o `<input type="number">` entrega `"1234.567"` e `parseBRLNumber` lê um ponto seguido de 3 dígitos como milhar (vira 1234567). Quem digita três casas decimais ganha um valor mil vezes maior. 🟡 Não reproduzido.
4. **Seguro de 0,5%:** a taxa é fixa no código. Vem de contrato ou política? O valor é usado por alguém além da tela? (busca em `src/` só acha `insurance_cost` no PDF.)
5. **Campos que sobram (RN-11 e RN-22):** limpar `elevatorItems`, serviço de transporte e Munck quando o interruptor ou o tipo é desfeito?
6. **Fotos:** falha de upload silenciosa, limite de 5 MB não validado, sem remoção na edição, arquivos órfãos se o `INSERT` falhar, mesmo bucket de documentos de viagem. Qual política de retenção e de acesso vale?
7. **Nome do campo `cargo_photo_path`:** guarda a foto do **local de descarga**. Manter o nome ou renomear?
8. **Resumo para Cotação:** o cotador não vê valor declarado, fragilidade, datas, horários, restrições, prefeitura nem fotos. É falta ou escolha?
9. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M4).
10. **Auditoria no cliente:** igual a M2 a M4.
11. **Edição que não se desliga ao cancelar:** o `resetForm` de M5 (`:564-616`) também não limpa `editMode`/`editReqId`/`editEdition`; mesmo padrão de M1 a M4. Não reproduzido. 🟡
12. **Telefone do recebedor:** sem máscara, sem validação, e é o contato usado por quem faz a entrega.
13. **Testes:** não há teste de rota para M5. Há teste do bloco M5 do PDF (`template.test.ts:100`); não achei teste de `getM5SummaryItems`. 🔴
14. **Cobertura:** `freight.tsx` e `m5-freight-summary.ts` foram lidos por inteiro. Falta ler o uso do resumo dentro de `quoting.tsx`, `approval.tsx` e `purchasing.tsx`, e como a Cotação trata M5 além do resumo.
15. **`code-analysis.md` L7:** corrigir a nota de que `additional_equipment` não aparece (RN-39).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/freight.tsx` | `FreightPage`, `validateStep`, `handleSubmit`, `handleCargoPics`, `removeCargoPic`, `add/remove/updateElevatorItem`, `updateEquipmentRow`, `insuranceCost`, `loadTickets`, efeito de edição/duplicação, rascunho, render dos 4 passos | 🟢 |
| `src/lib/m5-freight-summary.ts` | `getM5SummaryItems`, tabelas de rótulos | 🟢 |
| `src/lib/number.ts` | `parseBRLNumber` (lido por inteiro) | 🟢 |
| `src/features/requisitions/client.ts` | `updateRequisitionClient` | 🟢 |
| `src/features/requisitions/api.ts` | `updateRequisition` | 🟢 |
| `src/features/pdf/template.ts` | Bloco M5 (`:269-410`, `:668-760`) | 🟡 (lido em trechos) |
| `src/routes/quoting.tsx`, `approval.tsx`, `purchasing.tsx` | Chamadas a `getM5SummaryItems` (`:979`, `:1337`, `:499`) | 🟡 (só as chamadas) |
| `src/components/ui/stepper.tsx` | `Stepper` (só navega para trás) | 🟢 |
