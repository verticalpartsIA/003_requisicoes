# requisicoes-m6-locacao

> Spec `requirements.md` da unit **M6 — Locação**.
> Fonte principal: `src/routes/rental.tsx` (1017 linhas, lido por inteiro). Consumo: bloco M6 de `src/features/pdf/template.ts` (`:413-427`) e bloco M6 de `src/routes/movimentacoes.tsx` (`:786-836`), ambos lidos nos trechos citados. Edição: `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M6 é o módulo em que o colaborador pede **locação temporária de equipamentos ou veículos** (guindaste, plataforma, andaime, gerador, empilhadeira, paleteira etc.). Informa uma ou mais categorias, a quantidade, o período e o local de entrega. Quando a categoria exige **ART** (Anotação de Responsabilidade Técnica), abre uma seção de segurança e documentação. Vira uma `requisitions` com `module = 'M6'`, status inicial `GESTOR`, e segue o fluxo V2–V5. 🟢

Tem **passo de Revisão** (4 passos), ao contrário de M3, M4 e M5, que enviam direto do último passo. 🟢 (`rental.tsx:81-86`)

## Responsabilidades

- Wizard em 4 passos: **Equipamento → Período → Justificativa → Revisão**. 🟢
- Escolher uma ou mais categorias entre 14 opções e informar quantidade, especificações e se atende uma obra. 🟢
- Detectar equipamentos que exigem ART e coletar: situação da ART, exigência de indução de segurança e norma do cliente (arquivo). 🟢
- Calcular os dias de locação e marcar a **locação longa** (mais de 30 dias). 🟢
- Gravar `module_data` em `requisitions` e o evento `REQUISITION_CREATED` em `audit_logs`, a partir da própria rota. 🟢
- Enviar a norma do cliente ao bucket `travel-docs` (pasta `m6/<user-id>/`). 🟢
- Permitir **editar** um ticket reaberto e **duplicar** um existente. 🟢
- Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`). 🟢
- Persistir rascunho do wizard em `sessionStorage` (`vpreq_m6`), sem o arquivo. 🟢

## Regras de Negócio

### Equipamento (passo 1)

- **RN-01** — Toda requisição M6 nasce com `status = 'GESTOR'`. 🟢 (`:468`)
- **RN-02** — Categoria: seleção **múltipla**, ao menos uma. Categorias: `GUINDASTE`, `PLATAFORMA`, `ANDAIME`, `BETONEIRA`, `ESCAVADEIRA`, `GERADOR`, `COMPRESSOR`, `EMPILHADEIRA`, `PALETEIRA_HIDRAULICA`, `PALETEIRA_ELETRICA`, `CAMINHAO_MUNCK`, `CHAPA`, `VEICULO`, `OUTRO`. 🟢 (`:41-56`, `:337`)
- **RN-03** — Quantidade obrigatória e maior que zero; vale **uma** quantidade para o conjunto das categorias (não por categoria). 🟢 (`:341-344`)
- **RN-04** — Especificações técnicas: opcionais, sem `maxLength`. 🟢 (`:682-690`)
- **RN-05** — "É para atender uma obra?" é obrigatório (`sim`/`nao`). Com `sim`, o número da obra é obrigatório. Com `nao`, `project_number` é gravado como `null`. 🟢 (`:345-352`, `:422`)
- **RN-06** — `is_construction_site` é gravado como booleano. Ao carregar um ticket sem o campo, vale `true` se houver `project_number`. 🟢 (`:245-248`)
- **RN-07** — O código mantém o campo legado `category` (primeira categoria) ao lado de `categories`. Ao ler, aceita `categories` (lista) ou, na falta dela, `category` (texto) — o mesmo vale para o rascunho. 🟢 (`:190-191`, `:240-242`, `:417-418`)

### ART e segurança (seção condicional do passo 1)

- **RN-08** — `needsArt` é **derivado**: verdadeiro se alguma categoria escolhida está em `ART_REQUIRED_CATEGORIES` (`GUINDASTE`, `PLATAFORMA`, `ANDAIME`, `ESCAVADEIRA`, `CAMINHAO_MUNCK`). Um comentário no código diz que a lista é "ajustável conforme a política interna". 🟢 (`:58-66`, `:133-136`)
- **RN-09** — Com `needsArt`, aparece a seção "Segurança e Documentação" com três itens: situação da ART (rádio), indução de segurança (caixa) e norma do cliente (arquivo). A própria tela diz "Esta seção é opcional". 🟢 (`:610-680`)
- **RN-10** — Situação da ART: `EMITIR` ("Não, precisamos emitir"), `TEMOS` ("Sim, já temos") ou `NAO_SEI`. O valor **padrão é `EMITIR`**, então um usuário que não toca no rádio grava "precisa emitir". 🟢 (`:68-72`, `:128`)
- **RN-11** — Só quando `needsArt` é verdadeiro o código grava `art_status`, `needs_security_induction` e `client_norm_path`; caso contrário saem `null`, `false` e `null`. `needs_art` é sempre gravado. 🟢 (`:423-426`)
- **RN-12** — A norma do cliente aceita `.pdf`, `.doc`, `.docx` e imagens; **não há validação de tamanho**. Vai para `m6/<user-id>/<timestamp>.<ext>` no bucket `travel-docs`. Falha no envio só gera `console.warn`: o ticket é criado **sem** o documento e o usuário vê sucesso. 🟢 (`:405-414`, `:659`)
- **RN-13** — O envio do arquivo acontece se houver arquivo escolhido, **mesmo que `needsArt` tenha deixado de ser verdadeiro** (ex.: trocou a categoria depois). Nesse caso o arquivo sobe e fica no bucket, mas `client_norm_path` sai `null`: arquivo órfão. 🟢 (`:406`, `:426`)

### Período (passo 2)

- **RN-14** — Data de início e data de término são obrigatórias. A de início vira `desired_date`. 🟢 (`:355-362`, `:462`)
- **RN-15** — O calendário de início bloqueia datas anteriores a hoje; o de término bloqueia datas anteriores ao início (ou a hoje). Além disso `validateStep` recusa término anterior ao início. 🟢 (`:363-366`, `:771`, `:803`)
- **RN-16** — `rentalDays = differenceInCalendarDays(término, início)`: início e término no **mesmo dia** dão **0** dia(s); de um dia para o seguinte, 1. O aviso de período só aparece quando `rentalDays > 0`. 🟢 (`:147-150`, `:813`)
- **RN-17** — **Locação longa**: `rentalDays > 30` (`LONG_RENTAL_DAYS`). A tela mostra aviso laranja "requer contrato especial e justificativa detalhada"; o "contrato especial" não é tratado em nenhum outro lugar do código desta unit. 🟢 (`:89`, `:152`, `:822-827`)
- **RN-18** — Local de entrega obrigatório (`trim`); campo único de texto, sem `maxLength`. 🟢 (`:367-370`)

### Justificativa (passo 3)

- **RN-19** — A urgência é **escolhida** entre `LOW`, `MEDIUM`, `HIGH` e `URGENT`, e é obrigatória. Não há escalonamento `GESTOR_URGENT`. 🟢 (`:373`, `:495-513`)
- **RN-20** — Justificativa: de 10 a 500 caracteres (o máximo é `maxLength` HTML). 🟢 (`:377`, `:900`)
- **RN-21** — Em locação longa, a justificativa exige **no mínimo 50 caracteres**; a regra é checada no passo 3, **com os dias calculados no passo 2**. Se o usuário voltar e encurtar o período para 30 dias ou menos, a exigência some. 🟢 (`:381-386`)
- **RN-22** — A regra de 50 caracteres só vale para a **criação e a edição pela tela**; nada a impõe no servidor. 🟡 (a edição passa pelo servidor, ver lacuna 8)

### Revisão (passo 4)

- **RN-23** — O passo de Revisão mostra categorias (com rótulo), quantidade, urgência, obra, especificações, início, término, local de entrega e justificativa. **Não mostra** situação da ART, indução de segurança, norma anexada nem o aviso de locação longa. O botão final diz "Salvar Edição" na edição e "Enviar Requisição" na criação. 🟢 (`:915-981`, `:1001-1010`)

### Gravação, edição e duplicação

- **RN-24** — Título: `"Locação: <rótulos das categorias unidos por ' + '> — <N> dia(s)"`; sem categorias o rótulo é "Locação". Mesmo título na criação, na edição e nas notificações. 🟢 (`:154-160`, `:458`, `:437`, `:500`)
- **RN-25** — A `description` da requisição recebe a **justificativa** (o mesmo texto de `justification`), ao contrário de M1 a M5, que guardam um texto próprio. 🟢 (`:459`)
- **RN-26** — `module_data` guarda: `categories`, `category`, `specs`, `quantity`, `is_construction_site`, `project_number`, `needs_art`, `art_status`, `needs_security_induction`, `client_norm_path`, `start_date`, `end_date`, `rental_days`, `delivery_location`, `long_rental`. 🟢 (`:416-432`)
- **RN-27** — `quantity` é gravado com `parseInt`: "1,5" ou "1.5" viram 1; o campo numérico também aceita notação científica ("1e2"), que `parseInt` lê como 1. 🟡 (`:420`, `:693-697`)
- **RN-28** — Falha ao gravar `audit_logs` só gera `console.warn`. Se a busca do ticket recém-criado não achar nada, **a auditoria é pulada** e o toast mostra ticket vazio. 🟢 (`:483-493`)
- **RN-29** — Duplicar copia categorias, especificações, quantidade, obra, situação da ART, indução, local de entrega, urgência e justificativa, **exceto** as datas e a norma anexada (comentário no código explica); mostra `toast.info` com o ticket de origem. 🟢 (`:230-234`, `:253-260`)
- **RN-30** — Editar usa `updateRequisition` (servidor): incrementa `edition`, regra de reabertura para `ABERTO` (ver unit M1, RN-17). A norma antiga é mantida se nenhuma nova for escolhida; **não há como removê-la** na tela (só trocar). 🟢 (`:256-258`, `:405`, `:672-674`)
- **RN-31** — Carregar para edição ou duplicação filtra por `ticket_number` **e** `module = 'M6'`; um número de outro módulo cai em "Requisição não encontrada." 🟢 (`:219-228`)
- **RN-32** — `resetForm` **zera também** `editMode`, `editReqId` e `editEdition`. Em M1 a M5 isso não acontece (lacuna de "edição que não se desliga ao cancelar"); M6 já tem o comportamento desejado. 🟢 (`:329-331`)
- **RN-33** — Carregar um ticket para edição ou duplicação **apaga o rascunho** da sessão (`sessionStorage.removeItem`). 🟢 (`:264`)

### Consumo dos dados por outras telas

- **RN-34** — O PDF tem bloco **dedicado** de M6 com: categorias, especificações, quantidade, dias de locação, início, término e local de entrega. **Não imprime**: obra, ART, indução, norma nem locação longa. As categorias saem como **valores crus** do enum (`GUINDASTE + ANDAIME`), sem rótulo. 🟢 (`template.ts:413-427`)
- **RN-35** — A tela de **Movimentações** mostra: categorias (também crus), quantidade, número da obra, dias, início, término, local, especificações e, se houver ART, a situação da ART e a indução, mais um link para a norma. 🟢 (`movimentacoes.tsx:786-836`)
- **RN-36** — Cotação, Aprovação e Compra **não têm resumo próprio de M6** (ao contrário de M5, que usa `getM5SummaryItems`): nenhuma delas importa algo específico de M6. 🟡 Verifiquei por busca em `src/`; não li o código dessas telas por inteiro.

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Escolher categorias, quantidade, especificações e obra (passo 1) | Must | RN-02 a RN-07 |
| RF-02 | Detectar equipamento que exige ART e coletar os dados de segurança | Should | RN-08 a RN-13 |
| RF-03 | Informar período e local de entrega (passo 2) | Must | RN-14 a RN-18 |
| RF-04 | Marcar locação longa e exigir justificativa maior | Must | RN-17 e RN-21 |
| RF-05 | Escolher urgência e justificativa (passo 3) | Must | RN-19 a RN-21 |
| RF-06 | Revisar antes de enviar (passo 4) | Should | RN-23 |
| RF-07 | Criar a requisição M6 com status `GESTOR` e `desired_date` = início | Must | Linha em `requisitions`, `module = M6` |
| RF-08 | Gravar `REQUISITION_CREATED` em `audit_logs` | Must | Evento com `new_status = GESTOR` e `details { module: M6, urgency }` |
| RF-09 | Notificar VP Click `V1` e WhatsApp `LIDER_CIENCIA` | Should | Falha de notificação não desfaz a criação |
| RF-10 | Anexar a norma do cliente | Could | RN-12 e RN-13 |
| RF-11 | Editar ticket reaberto com ordinal da edição | Must | `edition` sobe; vai para `/logs` |
| RF-12 | Duplicar ticket sem datas e sem norma | Should | RN-29 |
| RF-13 | Salvar e restaurar rascunho (sem arquivo) | Could | Reabrir restaura passo e campos |
| RF-14 | Listar as últimas 20 requisições M6 | Must | `loadTickets` ordenado por criação |
| RF-15 | Exibir os dados de M6 no PDF e em Movimentações | Should | RN-34 e RN-35 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS) | `rental.tsx:456` | 🟢 |
| Segurança | A **edição** usa server function com service-role e sem token de sessão (igual M1 a M5) | `api.ts:12-27` | 🔴 |
| Integridade | `INSERT` e `SELECT` do ticket separados (comentário: "para não acionar policy de SELECT durante INSERT"), sem transação | `rental.tsx:473` | 🟢 |
| Integridade | A norma sobe **antes** do `INSERT`; se o `INSERT` falhar, o arquivo fica órfão | `:405-414`, `:456` | 🟡 |
| Resiliência | Notificações fire-and-forget (`.catch(console.warn)`) | `:496-513` | 🟢 |
| Resiliência | Falha de upload é silenciosa (RN-12) | `:412` | 🟢 |
| Usabilidade | Rascunho em `sessionStorage`; erro por campo (`stepAttempted`); revisão antes de enviar | `:182-208`, `:270-310`, `:915` | 🟢 |
| Privacidade | A norma do cliente fica em `travel-docs`, o mesmo bucket dos documentos de viagem de M2 e das fotos de M5 | `:410` | 🟡 |
| Segurança | A lista de categorias que exigem ART é uma constante do código, não uma tabela | `:58-66` | 🟢 |

> Inferido a partir do código. Validar com a equipe de segurança do trabalho e de compras.

## Critérios de Aceitação

```gherkin
Cenário: Criar locação simples
  Dado a categoria "Gerador", quantidade 1 e "É para atender uma obra?" igual a "Não"
  E início hoje, término daqui a 5 dias e local de entrega "Pátio da fábrica"
  E urgência "Média" e justificativa com 10+ caracteres
  Quando o usuário confere a revisão e envia
  Então é criada uma requisição M6 com status "GESTOR"
  E o título é "Locação: Gerador — 5 dia(s)"
  E a data desejada é o início
  E é gravado o evento REQUISITION_CREATED

Cenário: Várias categorias
  Dado as categorias "Guindaste" e "Caminhão Munck"
  Quando o usuário envia
  Então o título é "Locação: Guindaste + Caminhão Munck — N dia(s)"
  E module_data.category é "GUINDASTE" e module_data.categories tem as duas

Cenário: Equipamento que exige ART
  Dado a categoria "Andaime Tubular"
  Quando o usuário está no passo "Equipamento"
  Então vê a seção "Segurança e Documentação" com o aviso de ART
  E a situação da ART já está em "Não, precisamos emitir"

Cenário: ART não exigida
  Dado a categoria "Betoneira"
  Quando o usuário envia
  Então needs_art é falso, art_status é null e needs_security_induction é falso

Cenário: Obra exige número
  Dado "É para atender uma obra?" igual a "Sim" e número da obra em branco
  Quando o usuário tenta avançar do passo "Equipamento"
  Então vê "Informe o número da obra."

Cenário: Término anterior ao início
  Dado data de início e data de término anterior
  Quando o usuário tenta avançar do passo "Período"
  Então vê "Data de término deve ser igual ou posterior ao início."

Cenário: Mesmo dia
  Dado início e término no mesmo dia
  Quando o usuário envia
  Então o título termina em "— 0 dia(s)" (comportamento atual, ver RN-16)

Cenário: Locação longa
  Dado um período de 45 dias
  Quando o usuário está no passo "Período"
  Então vê "Locação longa: 45 dias — requer contrato especial e justificativa detalhada"
  E, no passo "Justificativa", com menos de 50 caracteres, vê "Locação acima de 30 dias requer justificativa detalhada (mín. 50 caracteres)."

Cenário: Norma que falha no envio
  Dado uma norma anexada e falha no upload
  Quando o usuário envia
  Então a requisição é criada sem o documento e o usuário vê sucesso (comportamento atual, ver RN-12)

Cenário: Duplicar locação
  Dado um ticket M6 existente com datas e norma
  Quando o usuário duplica
  Então os campos são copiados, as datas ficam em branco e a norma não é herdada
  E o título do diálogo mostra o ticket de origem

Cenário: Editar locação
  Dado um ticket M6 reaberto com norma anexada
  Quando o usuário edita e envia
  Então a norma é mantida, "edition" sobe e o botão dizia "Salvar Edição"

Cenário: Cancelar uma edição
  Dado um ticket em edição
  Quando o usuário cancela e clica "Nova Requisição"
  Então o diálogo abre como nova requisição (comportamento correto de M6, ver RN-32)
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar M6 `GESTOR` | Must | Entrada do fluxo de locação |
| Categorias, quantidade, período, local, urgência e justificativa | Must | Campos obrigatórios |
| Locação longa com justificativa de 50 caracteres | Must | Regra de negócio explícita |
| `REQUISITION_CREATED` | Must | Rastro do ciclo (ver ressalva sobre gravação no cliente) |
| Edição de ticket reaberto | Must | Único caminho de reenvio após devolução |
| Seção de ART e segurança | Should | Regra explícita, mas marcada como "opcional" na tela |
| Revisão | Should | Conferência antes de enviar |
| Duplicar | Should | Atalho |
| Notificações | Should | Não bloqueiam |
| Norma do cliente | Could | Opcional e sem garantia de envio |
| Rascunho | Could | Conveniência |

> Prioridade inferida por posição na cadeia e pelas regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **ART:** a seção é "opcional" e a situação nasce como "precisamos emitir". Quem trata a ART depois (Compras? Segurança do trabalho)? O valor padrão é intencional? A lista `ART_REQUIRED_CATEGORIES` (5 itens) é a política vigente? Falta, por exemplo, `GERADOR` ou `EMPILHADEIRA`?
2. **Indução de segurança só com ART:** a pergunta "a obra exige indução?" aparece apenas se há equipamento com ART. Uma betoneira numa obra com indução obrigatória não registra isso.
3. **Revisão incompleta:** o passo de Revisão não mostra ART, indução nem norma. Intencional?
4. **Locação longa:** o aviso fala em "contrato especial"; algum processo trata `long_rental`? Ninguém lê o campo fora da rota (busca em `src/`). 🟡
5. **0 dia(s):** locação de um único dia (início = término) grava `rental_days = 0` e título "0 dia(s)". Contar o dia inicial era o desejado?
6. **PDF e Movimentações com categorias cruas:** `GUINDASTE + ANDAIME` em vez de "Guindaste + Andaime Tubular"; o PDF não traz obra, ART, indução nem norma. Falta ou escolha?
7. **Cotação, Aprovação e Compra sem resumo de M6:** o cotador vê categorias, período e ART? (M5 tem resumo próprio, M6 não.)
8. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M5); a regra de 50 caracteres e o prazo de término só valem na tela.
9. **Auditoria no cliente:** igual a M2 a M5.
10. **Norma do cliente:** falha de upload silenciosa; sem limite de tamanho; arquivo órfão se `needsArt` virar falso (RN-13) ou se o `INSERT` falhar; sem remoção na edição; mesmo bucket dos documentos de viagem. Qual política vale?
11. **Quantidade única:** um pedido de "2 guindastes + 1 gerador" vira quantidade 2 para tudo? Como o comprador sabe?
12. **Efeito de carga com a sessão:** o efeito que carrega o ticket para edição/duplicação depende de `session` (`:268`). Se a sessão for renovada com `?edit=` ainda na URL, o efeito pode rodar de novo e reabrir o diálogo, sobrescrevendo o que o usuário digitou. 🟡 Não reproduzido; o mesmo padrão aparece em M1 a M5 (não confirmei nas demais units).
13. **Testes:** não há teste de rota para M6; `modules.test.tsx:67` só confere o formato do número do ticket. 🔴
14. **Cobertura:** `rental.tsx` foi lido por inteiro. Falta ler como Cotação, Aprovação e Compra tratam M6, e o restante de `movimentacoes.tsx`.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/rental.tsx` | `RentalPage`, `validateStep`, `handleNext`, `handleSubmit`, `needsArt`, `rentalDays`, `isLongRental`, `categoryLabel`, `loadTickets`, efeito de edição/duplicação, rascunho, render dos 4 passos | 🟢 |
| `src/features/requisitions/client.ts` | `updateRequisitionClient` | 🟢 |
| `src/features/requisitions/api.ts` | `updateRequisition` | 🟢 |
| `src/features/pdf/template.ts` | Bloco M6 (`:413-427`) e rótulo `M6: "Locação"` (`:48`) | 🟡 (lido em trechos) |
| `src/routes/movimentacoes.tsx` | Bloco M6 (`:786-836`) | 🟡 (lido em trecho) |
| `src/components/ui/stepper.tsx` | `Stepper` (só navega para trás) | 🟢 |
