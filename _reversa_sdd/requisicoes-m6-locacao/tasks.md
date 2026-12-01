# requisicoes-m6-locacao, Tarefas de Implementação

> Sequência executável para reimplementar a unit M6 (Locação) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions` e `audit_logs` e trigger `generate_ticket_number` (ver `_reversa_sdd/erd-complete.md`)
- [ ] RLS permite `INSERT` ao solicitante em `requisitions` e `audit_logs`
- [ ] Bucket de Storage `travel-docs` com política que deixa o solicitante gravar em `m6/<user-id>/`
- [ ] Componentes de UI: `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Input`, `Textarea`, `Dialog`
- [ ] `friendlySupabaseError` e `parseLocalDate`
- [ ] `date-fns` com locale `ptBR` (`differenceInCalendarDays`, `startOfDay`, `format`)
- [ ] Clients de notificação (`vpclick`, `whatsapp`) e `updateRequisitionClient` (unit `requisicoes-m1-produtos`, T-13)
- [ ] Sessão e perfil via `useAuth`

## Tarefas

- [ ] T-01, Criar a rota `/rental` com `validateSearch` aceitando `edit` e `duplicate`
  - Origem no legado: `src/routes/rental.tsx:91-98`
  - Critério de pronto: rota carrega e lê os dois parâmetros; título "M6 Locação — VPRequisições"
  - Confiança: 🟢

- [ ] T-02, Definir constantes e tipos: `EQUIPMENT_CATEGORIES` (14), `ART_REQUIRED_CATEGORIES` (5), `ART_STATUS_OPTIONS` (3), `URGENCY` (4), `STEPS` (Equipamento, Período, Justificativa, Revisão), `LONG_RENTAL_DAYS = 30`, `DIALOG_KEY = "vpreq_m6"`
  - Origem no legado: `rental.tsx:41-89`
  - Critério de pronto: valores idênticos aos enums de `design.md`
  - Confiança: 🟢

- [ ] T-03, Extrair rótulos de categoria e de situação da ART para **um módulo único** usado pela rota, pelo PDF e por Movimentações (melhoria)
  - Origem no legado: `rental.tsx:41-72`, `template.ts:413-427` (categorias cruas), `movimentacoes.tsx:798-802` (`ART_STATUS_LABELS` próprio)
  - Critério de pronto: PDF e Movimentações mostram "Guindaste + Andaime Tubular" em vez de `GUINDASTE + ANDAIME`; um enum novo muda em um só lugar
  - Confiança: 🟡 (melhoria proposta; ver Lacuna 6)

- [ ] T-04, Passo 1 (Equipamento): grade de 14 categorias com multi-seleção (ao menos uma), especificações (opcional), quantidade (padrão "1", maior que zero), "É obra?" e número da obra condicional; `project_number = null` quando "Não"
  - Origem no legado: `rental.tsx:336-353`, render em `:574-740`, gravação em `:416-422`
  - Critério de pronto: RN-02 a RN-06, com as mesmas mensagens de erro
  - Confiança: 🟢

- [ ] T-05, Derivar `needsArt` das categorias e abrir a seção "Segurança e Documentação": situação da ART (padrão `EMITIR`), indução de segurança e norma do cliente; gravar `art_status`, `needs_security_induction` e `client_norm_path` só com `needsArt` (senão `null`, `false`, `null`); `needs_art` sempre gravado
  - Origem no legado: `rental.tsx:58-72`, `:128`, `:133-136`, `:610-680`, `:423-426`
  - Critério de pronto: RN-08 a RN-11; categoria `BETONEIRA` não abre a seção
  - Confiança: 🟢

- [ ] T-06, **Rever o padrão da ART** (decisão de produto): `artStatus` nasce `EMITIR` e a tela diz "opcional"; avaliar começar vazio ou `NAO_SEI`
  - Origem no legado: `rental.tsx:128`, `:678` (RN-10)
  - Critério de pronto: quem não toca na seção não grava "precisa emitir" como se fosse resposta
  - Confiança: 🟡 (depende de decisão; Lacuna 1)

- [ ] T-07, **Parar de subir norma quando `needsArt` deixou de ser verdadeiro** (correção): limpar `clientNormFile` ao desmarcar a última categoria com ART, ou condicionar o envio a `needsArt`
  - Origem no legado: `rental.tsx:406`, `:426` (RN-13)
  - Critério de pronto: trocar de Guindaste para Betoneira e enviar não deixa arquivo órfão em `travel-docs/m6/`
  - Confiança: 🟡 (correção proposta; falha não reproduzida)

- [ ] T-08, Envio da norma do cliente: `.pdf`, `.doc`, `.docx` ou imagem, caminho `m6/<user-id>/<timestamp>.<ext>` em `travel-docs`; na edição, manter o caminho antigo se nenhum arquivo novo for escolhido; rótulo "Anexar documento" / "Trocar documento" / nome do arquivo
  - Origem no legado: `rental.tsx:405-414`, `:659-676`
  - Critério de pronto: arquivo no bucket e caminho em `module_data.client_norm_path`
  - Confiança: 🟢

- [ ] T-09, **Tornar o envio da norma confiável** (melhoria): validar tamanho e tipo, avisar o usuário se o upload falhar em vez de `console.warn`, tratar `upsert: true`, decidir o destino de órfãos (falha no `INSERT`) e permitir remover a norma na edição
  - Origem no legado: `rental.tsx:409-414`, `:672-674` (RN-12, RN-30)
  - Critério de pronto: falha de upload aparece na tela; ticket não nasce sem norma sem o usuário saber; norma pode ser removida na edição
  - Confiança: 🟡 (depende de decisão; Lacuna 10)

- [ ] T-10, **Permitir registrar indução de segurança sem ART** (decisão de produto): hoje a pergunta só aparece com equipamento que exige ART
  - Origem no legado: `rental.tsx:610-680`, `:423-426` (RN-09, RN-11)
  - Critério de pronto: betoneira numa obra com indução obrigatória consegue registrar isso, se o produto confirmar
  - Confiança: 🟡 (depende de decisão; Lacuna 2)

- [ ] T-11, Passo 2 (Período): calendário de início (bloqueia datas anteriores a hoje) e de término (bloqueia anteriores ao início); `validateStep` recusa término anterior ao início; local de entrega obrigatório (`trim`)
  - Origem no legado: `rental.tsx:354-371`, render em `:742-847`, limites em `:771`, `:803`
  - Critério de pronto: RN-14, RN-15 e RN-18; mensagem "Data de término deve ser igual ou posterior ao início."
  - Confiança: 🟢

- [ ] T-12, Calcular `rentalDays = differenceInCalendarDays(término, início)` e `isLongRental = rentalDays > 30`; aviso de período quando `rentalDays > 0` e aviso laranja de locação longa
  - Origem no legado: `rental.tsx:147-152`, `:813`, `:822-827`
  - Critério de pronto: 45 dias mostra "Locação longa: 45 dias — requer contrato especial e justificativa detalhada"
  - Confiança: 🟢

- [ ] T-13, **Decidir a contagem do dia inicial** (decisão de produto): hoje início = término dá 0 e o título sai "0 dia(s)"; `long_rental` nunca marca para um dia
  - Origem no legado: `rental.tsx:147-150`, `:458` (RN-16)
  - Critério de pronto: locação de um dia grava 1 (ou o produto confirma o 0 atual); título e `rental_days` coerentes
  - Confiança: 🟡 (depende de decisão; Lacuna 5)

- [ ] T-14, Passo 3 (Justificativa): quatro botões de urgência (obrigatório) e justificativa de 10 a 500 caracteres; em locação longa, mínimo de 50
  - Origem no legado: `rental.tsx:372-387`, render em `:849-912`
  - Critério de pronto: RN-19 a RN-21; mensagem "Locação acima de 30 dias requer justificativa detalhada (mín. 50 caracteres)."
  - Confiança: 🟢

- [ ] T-15, **Revalidar a regra de locação longa no envio** (melhoria): voltar ao passo 2 e encurtar o período não deixa passar uma justificativa curta sem aviso; avaliar também validar no servidor (RN-22)
  - Origem no legado: `rental.tsx:381-386`, `:398` (só valida o passo atual)
  - Critério de pronto: `handleSubmit` revalida os passos 1 a 3; a regra de 50 caracteres e o término depois do início não dependem só da tela
  - Confiança: 🟡 (correção proposta; Lacuna 8)

- [ ] T-16, Passo 4 (Revisão): resumo somente leitura (categorias com rótulo, quantidade, urgência, obra, especificações, início, término, local e justificativa); botão "Enviar Requisição" ou "Salvar Edição"
  - Origem no legado: `rental.tsx:914-981`, `:1001-1010`
  - Critério de pronto: RN-23; o passo não tem regra própria
  - Confiança: 🟢

- [ ] T-17, **Completar a Revisão** com situação da ART, indução, norma anexada e aviso de locação longa (melhoria)
  - Origem no legado: `rental.tsx:915-981` (RN-23)
  - Critério de pronto: o usuário vê o que a seção de ART gravou antes de enviar
  - Confiança: 🟡 (depende de decisão; Lacuna 3)

- [ ] T-18, `validateStep` por passo e `handleNext` com `stepAttempted` para destacar campos; `Stepper` só volta a passos anteriores
  - Origem no legado: `rental.tsx:336-387`, `stepper.tsx:31`
  - Critério de pronto: mensagens idênticas; `stepAttempted` zera a cada troca de passo
  - Confiança: 🟢

- [ ] T-19, Montar `moduleData` na forma do `design.md` e o título `"Locação: <categorias> — <N> dia(s)"`; `category = categories[0] ?? ""`; `specs = ""` quando vazio; `description` = justificativa
  - Origem no legado: `rental.tsx:154-160`, `:416-432`, `:458-459`
  - Critério de pronto: título e `module_data` idênticos ao legado
  - Confiança: 🟢

- [ ] T-20, **Ler a quantidade sem perder valor** (melhoria): `parseInt` aceita "1e2" e "1,5" como 1 e não há máximo; usar `Number` com `Number.isInteger` e limite superior
  - Origem no legado: `rental.tsx:420`, `:693-697` (RN-27)
  - Critério de pronto: "1e2" e "1,5" são recusados ou tratados de forma explícita
  - Confiança: 🟡 (correção proposta)

- [ ] T-21, Criar a requisição: `INSERT` em `requisitions` com `module='M6'`, `status='GESTOR'`, `urgency` escolhida, `desired_date` = início, solicitante com os fallbacks do perfil
  - Origem no legado: `rental.tsx:456-471`
  - Critério de pronto: linha criada; `ticket_number` gerado pela trigger
  - Confiança: 🟢

- [ ] T-22, Obter `id` e `ticket_number` de forma confiável (melhoria): `INSERT ... RETURNING` em vez de "última M6 do solicitante"; sem ticket achado, mostrar erro e não notificar com id vazio
  - Origem no legado: `rental.tsx:473-481` (comportamento a corrigir; RN-28)
  - Critério de pronto: dois envios simultâneos não trocam o ticket; a auditoria nunca é pulada em silêncio
  - Confiança: 🟡 (correção proposta; mesma de M1 a M5, ideal extrair uma função comum)

- [ ] T-23, Gravar `audit_logs` `REQUISITION_CREATED` (`new_status='GESTOR'`, `details {module:'M6', urgency}`); avaliar mover para o servidor
  - Origem no legado: `rental.tsx:483-493`
  - Critério de pronto: evento presente para todo ticket M6 criado
  - Confiança: 🟢 (original) / 🟡 (mover para o servidor; Lacuna 9)

- [ ] T-24, Notificações `V1` (VP Click) e `LIDER_CIENCIA` (WhatsApp) com o título da requisição, ambas com `.catch(console.warn)`; sem `GESTOR_URGENT`
  - Origem no legado: `rental.tsx:495-513`
  - Critério de pronto: falha de notificação não desfaz a criação
  - Confiança: 🟢

- [ ] T-25, Modo de edição: carregar por `ticket_number` **e** `module = 'M6'`, reidratar os campos (aceitando `categories` ou o legado `category`), guardar o caminho da norma antiga, restaurar datas via `parseLocalDate`, apagar o rascunho; envio via `updateRequisitionClient` com `desiredDate` = início, `description` = justificativa, ordinal "Nª Edição" e navegação a `/logs`
  - Origem no legado: `rental.tsx:214-268`, `:434-454`
  - Critério de pronto: `edition` sobe em 1; norma antiga mantida; ticket de outro módulo cai em "Requisição não encontrada."
  - Confiança: 🟢

- [ ] T-26, Modo duplicar: copiar tudo menos as datas e a norma; `toast.info` com o ticket de origem
  - Origem no legado: `rental.tsx:230-234`, `:253-260`
  - Critério de pronto: datas em branco; sem norma herdada; demais campos copiados
  - Confiança: 🟢

- [ ] T-27, **Preservar o `resetForm` de M6** (referência para M1 a M5): ele zera `editMode`, `editReqId` e `editEdition`; ao corrigir a lacuna "edição que não se desliga ao cancelar" nas outras rotas, usar este comportamento
  - Origem no legado: `rental.tsx:312-333` (RN-32)
  - Critério de pronto: cancelar uma edição e clicar "Nova Requisição" abre como nova e cria outro ticket
  - Confiança: 🟢

- [ ] T-28, **Evitar reabrir o diálogo quando a sessão é renovada** (correção): o efeito de carga depende de `session`; com `?edit=` na URL ele pode refazer a carga e descartar o que foi digitado
  - Origem no legado: `rental.tsx:268` (Lacuna 12)
  - Critério de pronto: renovar a sessão com `?edit=` na URL não recarrega o ticket nem apaga os campos
  - Confiança: 🟡 (correção proposta; não reproduzido)

- [ ] T-29, Rascunho em `sessionStorage` (`vpreq_m6`): salvar a cada mudança com o diálogo aberto, restaurar ao montar (aceitando `categories` ou `category`), sem o arquivo nem o caminho antigo; limpar em `resetForm`; melhoria: limpar também em "Cancelar"
  - Origem no legado: `rental.tsx:182-208`, `:270-310`
  - Critério de pronto: recarregar restaura passo e campos, datas incluídas
  - Confiança: 🟢 / 🟡 (melhoria)

- [ ] T-30, Diálogo que não fecha por clique fora nem por X (só "Cancelar" no passo 0 ou envio concluído)
  - Origem no legado: `rental.tsx:554-560`
  - Critério de pronto: `onOpenChange` só aceita abrir
  - Confiança: 🟢

- [ ] T-31, Listagem: últimas 20 requisições M6 (`TicketsTable`), ordenadas por criação
  - Origem no legado: `rental.tsx` (`loadTickets`, referência em `:514-516`)
  - Critério de pronto: colunas ticket, título, solicitante, urgência, status e data; recarrega após o envio
  - Confiança: 🟡 (trecho de `loadTickets` não relido nesta etapa)

- [ ] T-32, Bloco dedicado de M6 no PDF: categorias, especificações, quantidade, dias, início, término e local
  - Origem no legado: `src/features/pdf/template.ts:413-427`, rótulo `M6: "Locação"` em `:48`
  - Critério de pronto: o bloco imprime os campos acima
  - Confiança: 🟡 (vive na unit `pdf`; li só o trecho citado)

- [ ] T-33, **Ampliar o PDF e usar rótulos** (melhoria): incluir obra, ART, indução, norma e locação longa; usar o módulo único de T-03; criar teste do bloco M6 (hoje não existe)
  - Origem no legado: `template.ts:413-427` (RN-34)
  - Critério de pronto: cada campo novo aparece no PDF e tem teste em `template.test.ts`
  - Confiança: 🟡 (depende de decisão; Lacuna 6)

- [ ] T-34, Bloco M6 em Movimentações: categorias, quantidade, obra, dias, datas, local, especificações e, com ART, situação da ART, indução e link da norma (`StorageFileLink`)
  - Origem no legado: `src/routes/movimentacoes.tsx:786-836`
  - Critério de pronto: RN-35; com `needs_art` falso, os campos de ART não aparecem
  - Confiança: 🟡 (vive na unit `movimentacoes`; li só o trecho citado)

- [ ] T-35, **Criar resumo de M6 para Cotação, Aprovação e Compra** (melhoria, análogo a `getM5SummaryItems`), se o produto confirmar que o cotador deve ver categorias, período, ART e local
  - Origem no legado: ausência de resumo próprio de M6 (RN-36); modelo em `src/lib/m5-freight-summary.ts`
  - Critério de pronto: as três telas mostram o resumo; cada campo tem teste
  - Confiança: 🟡 (depende de decisão; Lacuna 7)

## Tarefas de Teste

> Não há teste de rota para M6 nem do bloco M6 do PDF no legado; `modules.test.tsx:67` só confere o formato do número do ticket. As tarefas abaixo são novas, salvo indicação.

- [ ] TT-01, Happy path: gerador, quantidade 1, sem obra, 5 dias, urgência média → M6 `GESTOR`, título `"Locação: Gerador — 5 dia(s)"`, `desired_date` = início, `REQUISITION_CREATED`
  - Referência: `requirements.md`, "Criar locação simples"
- [ ] TT-02, Várias categorias: título com `" + "`, `category = "GUINDASTE"`, `categories` com as duas
- [ ] TT-03, Categoria `ANDAIME` abre a seção de ART com `EMITIR` marcado; `BETONEIRA` grava `needs_art=false`, `art_status=null`, `needs_security_induction=false`
- [ ] TT-04, "É obra?" igual a "Sim" sem número → "Informe o número da obra."; com "Não", `project_number = null` mesmo se digitado antes
- [ ] TT-05, Quantidade zero, vazia, "1,5" e "1e2" (os dois últimos dependem de T-20)
- [ ] TT-06, Término anterior ao início → "Data de término deve ser igual ou posterior ao início."
- [ ] TT-07, Início = término: título "0 dia(s)" e `long_rental=false` (comportamento atual; muda com T-13)
- [ ] TT-08, 31 dias: `long_rental=true`, aviso no passo 2 e mínimo de 50 caracteres no passo 3; 30 dias não marca
- [ ] TT-09, Voltar ao passo 2 e encurtar para 30 dias: a exigência de 50 caracteres some (comportamento atual; muda com T-15)
- [ ] TT-10, Norma anexada com falha de upload: ticket criado sem norma (comportamento atual; muda com T-09)
- [ ] TT-11, Norma anexada e depois troca para categoria sem ART: arquivo sobe, `client_norm_path = null` (comportamento atual; muda com T-07)
- [ ] TT-12, `URGENT` não dispara `GESTOR_URGENT`
- [ ] TT-13, Duplicar: datas em branco, norma não herdada, demais campos copiados, `toast.info` com o ticket de origem
- [ ] TT-14, Editar: `edition` sobe, norma antiga mantida e vai a `/logs`; ticket de outro módulo → "Requisição não encontrada."
- [ ] TT-15, Cancelar uma edição e abrir "Nova Requisição" cria outro ticket (comportamento correto de M6)
- [ ] TT-16, Rascunho: recarregar restaura passo, campos e datas; a norma não volta; ticket antigo só com `category` é aceito
- [ ] TT-17, Falha em `audit_logs` ou ticket não achado não derruba a criação (comportamento atual) e, após T-22, mostra erro
- [ ] TT-18, Bloco M6 do PDF: campos impressos e rótulos (novo; depende de T-33)
- [ ] TT-19, Bloco M6 de Movimentações com e sem `needs_art`

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Verificar na base se existem M6 com `art_status` preenchido e `needs_art` falso, ou `needs_art` verdadeiro com `art_status = EMITIR` em massa (consequência do padrão da RN-10)
  - Origem no legado: `rental.tsx:128`, `:423-426`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-02, Listar arquivos em `travel-docs/m6/` sem caminho em nenhum `module_data` (órfãos de RN-13 e de falha no `INSERT`)
  - Origem no legado: `rental.tsx:405-414`, `:456`
  - Confiança: 🔴 (consulta ao Storage não executada)
- [ ] TM-03, Verificar `rental_days = 0` e títulos "0 dia(s)" (consequência de RN-16), caso T-13 mude a contagem
  - Origem no legado: `rental.tsx:147-150`, `:458`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-04, Tickets M6 antigos só com `category` (texto), sem `categories`, sem `is_construction_site` ou sem `long_rental`: edição, resumo, PDF e Movimentações devem tolerar
  - Origem no legado: `rental.tsx:240-248`
  - Confiança: 🟡
- [ ] TM-05, Se T-03 trocar os rótulos: tickets antigos continuam com os mesmos valores de enum; nada a migrar
  - Origem no legado: `rental.tsx:41-56`
  - Confiança: 🟢

## Ordem Sugerida

1. T-02, T-01, T-19, T-21: constantes, rota, `moduleData` e criação mínima. Dão o caminho ponta a ponta mais curto.
2. T-04, T-05, T-11, T-12, T-14, T-16, T-18: os quatro passos e a validação.
3. T-22 e T-23: ticket confiável e auditoria. Fazer logo após o caminho mínimo, para não herdar a corrida.
4. T-24, T-31: notificações e listagem.
5. T-08: envio da norma (depende do bucket).
6. T-25, T-26, T-27, T-29, T-30: edição, duplicação, `resetForm`, rascunho e diálogo.
7. T-32 e T-34: PDF e Movimentações (dependem das units `pdf` e `movimentacoes`).
8. Por último, por dependerem de decisão: T-03, T-06, T-07, T-09, T-10, T-13, T-15, T-17, T-20, T-28, T-33 e T-35.

Bloqueios: T-24 e T-25 dependem das units `vpclick`, `whatsapp-sla-links-rapidos` e `requisicoes-m1-produtos` (T-13). T-32 a T-35 dependem das units `pdf`, `movimentacoes`, `cotacao`, `aprovacao` e `compra`. T-08 e T-09 dependem da política do bucket `travel-docs`.

## Lacunas Pendentes (🔴)

1. **ART (T-05, T-06):** a seção é "opcional" e nasce em "precisamos emitir". Quem trata a ART depois? A lista de 5 categorias é a política vigente? Faltam `GERADOR` ou `EMPILHADEIRA`?
2. **Indução sem ART (T-10):** registrar a indução também para equipamentos sem ART?
3. **Revisão incompleta (T-17):** não mostrar ART, indução e norma é intencional?
4. **Locação longa:** algum processo trata `long_rental`? Nenhum código fora da rota lê o campo.
5. **0 dia(s) (T-13):** contar o dia inicial era o desejado?
6. **PDF e Movimentações (T-03, T-33):** categorias cruas e PDF sem obra, ART, indução e norma: falta ou escolha?
7. **Cotação, Aprovação e Compra (T-35):** o cotador deve ver categorias, período e ART?
8. **Autorização da edição (T-15):** `updateRequisition` sem token; a regra de 50 caracteres e o prazo só valem na tela.
9. **Auditoria no cliente (T-23):** mover para o servidor?
10. **Norma do cliente (T-07, T-09):** política de tamanho, tipo, falha, retenção, acesso e remoção; mesmo bucket dos documentos de viagem e das fotos de frete.
11. **Quantidade única:** "2 guindastes + 1 gerador" vira quantidade 2 para tudo? Como o comprador sabe?
12. **Efeito de carga com a sessão (T-28):** reproduzir e confirmar; o mesmo padrão aparece em M1 a M5.
13. **Testes:** M6 não tem teste de rota nem de PDF.
14. **Cobertura:** falta ler como Cotação, Aprovação e Compra tratam M6, o restante de `movimentacoes.tsx` e `loadTickets` de `rental.tsx`.
