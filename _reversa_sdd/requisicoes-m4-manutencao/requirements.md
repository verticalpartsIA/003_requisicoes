# requisicoes-m4-manutencao

> Spec `requirements.md` da unit **M4 — Manutenção**.
> Fonte principal: `src/routes/maintenance.tsx` (614 linhas, lido por inteiro). Edição: `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M4 é o módulo em que o colaborador pede **manutenção industrial** de um equipamento: identifica o equipamento (nome, TAG opcional, setor), descreve o problema, escolhe o tipo (corretiva, preventiva ou preditiva) e informa se a **máquina está parada**. Vira uma `requisitions` com `module = 'M4'`, status inicial `GESTOR`, e segue o fluxo V2–V5. 🟢

É o módulo mais simples do grupo M1–M4: 3 passos, **sem prazo** (`desired_date = null`), sem itens, sem arquivos e sem passo de Revisão. 🟢

## Responsabilidades

- Wizard em 3 passos: **Equipamento → Problema → Prioridade**. 🟢 (`maintenance.tsx:57`)
- Coletar nome do equipamento, TAG, setor, tipo de manutenção, descrição do problema e o indicador de máquina parada. 🟢
- Elevar a urgência para `URGENT` ao marcar "Máquina Parada?". 🟢
- Gravar `module_data` em `requisitions` e o evento `REQUISITION_CREATED` em `audit_logs`, a partir da própria rota. 🟢
- Permitir **editar** um ticket reaberto e **duplicar** um existente. 🟢
- Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`). 🟢
- Persistir rascunho do wizard em `sessionStorage` (`vpreq_m4`). 🟢

## Regras de Negócio

- **RN-01** — Toda requisição M4 nasce com `status = 'GESTOR'`. 🟢 (`:336`)
- **RN-02** — Não há data desejada: `desired_date` é sempre `null`, na criação e na edição. 🟢 (`:330`, `:307`)
- **RN-03** — A urgência é **escolhida** entre `LOW`, `MEDIUM`, `HIGH` e `URGENT`, e é obrigatória. 🟢 (`:50`, `:266`)
- **RN-04** — Ao **ligar** "Máquina Parada?", a urgência vira `URGENT` automaticamente. 🟢 (`:225-228`)
- **RN-05** — Ao **desligar** "Máquina Parada?", a urgência **não** volta ao valor anterior. 🟢 (`:227`, só age quando `checked`)
- **RN-06** — Depois de ligar "Máquina Parada?", o usuário pode **baixar** a urgência manualmente no passo 3, mesmo com o aviso "urgência elevada automaticamente" na tela. O código não trava a urgência. `machine_down = true` com urgência `LOW` é gravável. 🟢 (`:552`, `:534-541`)
- **RN-07** — Não há escalonamento `GESTOR_URGENT` em M4, mesmo com máquina parada ou `URGENT`. 🟢 (`:366-383`)
- **RN-08** — Nome do equipamento: obrigatório, de 3 a 200 caracteres. 🟢 (`:246`, `:456`)
- **RN-09** — Setor/Linha: obrigatório (texto não vazio após `trim`); sem `maxLength`. 🟢 (`:250`)
- **RN-10** — TAG/Patrimônio: opcional; sem `maxLength`. 🟢 (`:462-467`)
- **RN-11** — Tipo de manutenção obrigatório: `CORRETIVA`, `PREVENTIVA` ou `PREDITIVA`. 🟢 (`:44-48`, `:256`)
- **RN-12** — Descrição do problema: obrigatória, de 20 a 1000 caracteres. 🟢 (`:260`, `:508`)
- **RN-13** — Justificativa: obrigatória, de 10 a 500 caracteres. 🟢 (`:270`, `:578`)
- **RN-14** — Título: `"<equipamento>[ (<TAG>)] — <TIPO>"`, onde `<TIPO>` é o **valor** do enum (`CORRETIVA`), e não o rótulo ("Corretiva"). Ex.: `Prensa Hidráulica 200t (PH-001) — CORRETIVA`. 🟢 (`:291`)
- **RN-15** — Nas notificações, o título é `"<equipamento> — <TIPO>"`, **sem a TAG**, diferente do título gravado. 🟢 (`:370`, `:378`)
- **RN-16** — A `description` da requisição recebe a descrição do problema. 🟢 (`:327`)
- **RN-17** — `module_data` guarda `equipment_name`, `equipment_tag`, `sector`, `maintenance_type` e `machine_down`. 🟢 (`:292-298`)
- **RN-18** — Duplicar copia todos os campos e mostra `toast.info` com o ticket de origem. Como não há data, não há o que omitir. 🟢 (`:167-171`)
- **RN-19** — Editar usa `updateRequisition` (servidor): incrementa `edition`, regra de reabertura para `ABERTO` (ver unit M1, RN-17). Sem itens a sincronizar. A `urgency` é a escolhida, sem recálculo. 🟢
- **RN-20** — Falha ao gravar `audit_logs` só gera `console.warn`. Se a busca do ticket recém-criado não achar nada, **a auditoria é pulada** e o toast mostra ticket vazio. 🟢 (`:351-361`)
- **RN-21** — Nenhum código fora da rota lê `machine_down`, `equipment_tag` ou `maintenance_type` (busca em `src/`). Só chegam ao PDF pelo dump genérico `Object.entries(moduleData)`, já que M4 não tem bloco dedicado. 🟢 (busca) 🟡 (PDF, vem do `code-analysis.md`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Informar nome, TAG e setor do equipamento (passo 1) | Must | RN-08, RN-09 e RN-10 |
| RF-02 | Informar tipo, descrição e "Máquina Parada?" (passo 2) | Must | RN-11, RN-12 e RN-04 |
| RF-03 | Escolher urgência e justificativa (passo 3) | Must | RN-03 e RN-13 |
| RF-04 | Criar a requisição M4 com status `GESTOR` e sem data desejada | Must | Linha em `requisitions`, `module = M4`, `desired_date = null` |
| RF-05 | Gravar `REQUISITION_CREATED` em `audit_logs` | Must | Evento com `new_status = GESTOR` e `details { module: M4, urgency }` |
| RF-06 | Notificar VP Click `V1` e WhatsApp `LIDER_CIENCIA` | Should | Falha de notificação não desfaz a criação |
| RF-07 | Editar ticket reaberto com ordinal da edição | Must | `edition` sobe; vai para `/logs` |
| RF-08 | Duplicar ticket | Should | Campos copiados; `toast.info` |
| RF-09 | Salvar e restaurar rascunho | Could | Reabrir restaura passo e campos |
| RF-10 | Listar as últimas 20 requisições M4 | Must | `loadTickets` ordenado por criação |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS) | `maintenance.tsx:324` | 🟢 |
| Segurança | A **edição** usa server function com service-role e sem token de sessão (igual M1, M2 e M3) | `api.ts:12-27` | 🔴 |
| Integridade | `INSERT` e `SELECT` do ticket separados (comentário: "para não acionar policy de SELECT durante INSERT"), sem transação | `maintenance.tsx:341` | 🟢 |
| Resiliência | Notificações fire-and-forget (`.catch(console.warn)`) | `maintenance.tsx:366-383` | 🟢 |
| Usabilidade | Rascunho em `sessionStorage`; erro por campo (`stepAttempted`) | `maintenance.tsx:127-146`, `:190-222` | 🟢 |
| Privacidade | M4 não coleta documentos pessoais nem fotos | `maintenance.tsx` (sem upload) | 🟢 |

> Inferido a partir do código. Validar com a equipe de operações.

## Critérios de Aceitação

```gherkin
Cenário: Criar requisição de manutenção
  Dado o equipamento "Prensa Hidráulica 200t", TAG "PH-001" e setor "Linha 3"
  E tipo "Corretiva" e descrição do problema com 20+ caracteres
  E urgência "Média" e justificativa com 10+ caracteres
  Quando o usuário envia
  Então é criada uma requisição M4 com status "GESTOR" e sem data desejada
  E o título é "Prensa Hidráulica 200t (PH-001) — CORRETIVA"
  E é gravado o evento REQUISITION_CREATED

Cenário: Máquina parada eleva a urgência
  Dado que o usuário liga "Máquina Parada?"
  Quando abre o passo "Prioridade"
  Então a urgência já está em "Urgente"
  E aparece o aviso "Máquina parada — urgência elevada automaticamente para URGENTE"

Cenário: Desligar máquina parada
  Dado "Máquina Parada?" ligado e urgência "Urgente"
  Quando o usuário desliga "Máquina Parada?"
  Então a urgência continua "Urgente" (comportamento atual, ver RN-05)

Cenário: Baixar a urgência com máquina parada
  Dado "Máquina Parada?" ligado
  Quando o usuário escolhe "Baixa" no passo "Prioridade" e envia
  Então a requisição é criada com machine_down = true e urgência "LOW" (comportamento atual, ver RN-06)

Cenário: Equipamento e setor obrigatórios
  Dado nome com 2 caracteres ou setor vazio
  Quando o usuário tenta avançar do passo "Equipamento"
  Então vê "Nome do equipamento deve ter pelo menos 3 caracteres." ou "Informe o setor."

Cenário: Descrição curta
  Dado descrição do problema com menos de 20 caracteres
  Quando o usuário avança
  Então vê "Descrição do problema deve ter pelo menos 20 caracteres."

Cenário: Máquina parada não escalona
  Dado uma requisição M4 com urgência "URGENT"
  Quando é criada
  Então nenhuma notificação GESTOR_URGENT é disparada

Cenário: Duplicar manutenção
  Dado um ticket M4 existente
  Quando o usuário duplica
  Então todos os campos são copiados e o título do diálogo mostra o ticket de origem
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar M4 `GESTOR` | Must | Entrada do fluxo de manutenção |
| Equipamento, setor, tipo, descrição, urgência e justificativa | Must | Campos obrigatórios |
| Elevação para `URGENT` com máquina parada | Should | Regra de negócio explícita, mas contornável (RN-05 e RN-06) |
| `REQUISITION_CREATED` | Must | Rastro do ciclo (ver ressalva sobre gravação no cliente) |
| Edição de ticket reaberto | Must | Único caminho de reenvio após devolução |
| Duplicar | Should | Atalho |
| Notificações | Should | Não bloqueiam |
| TAG | Could | Opcional |
| Rascunho | Could | Conveniência |

> Prioridade inferida por posição na cadeia e pelas regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Máquina parada e urgência:** a regra deveria impedir baixar a urgência enquanto `machine_down` estiver ligado? E desligar deveria restaurar a urgência anterior? Hoje nenhuma das duas coisas acontece.
2. **Escalonamento:** em M2 viagem urgente dispara `GESTOR_URGENT`. Uma máquina parada, que costuma ser mais crítica, não dispara nada em M4. Intencional?
3. **Sem data desejada:** `desired_date = null` em todo M4. Os relatórios, o SLA e a Cotação toleram `null`? Não verifiquei.
4. **Quem usa `machine_down`, `equipment_tag` e `maintenance_type`?** Nenhum código fora da rota os lê. Analytics, Cotação e Aprovação mostram essa informação?
5. **Título com o enum cru:** `— CORRETIVA` no título e nas notificações é intencional, ou o rótulo "Corretiva" era o desejado?
6. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M3).
7. **Auditoria no cliente:** igual a M2 e M3.
8. **Edição que não se desliga ao cancelar:** o `resetForm` de M4 (`:230-242`) também não limpa `editMode`/`editReqId`; mesmo padrão registrado em M1 a M3. Não reproduzido. 🟡
9. **Testes:** não há teste de rota para M4 em `src/routes/__tests__`. 🔴
10. **Cobertura:** `maintenance.tsx` foi lido por inteiro. Falta ler como a Cotação, a Aprovação e o PDF tratam M4.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/maintenance.tsx` | `MaintenancePage`, `validateStep`, `handleSubmit`, `handleMachineDown`, `loadTickets`, efeito de edição/duplicação, rascunho, render dos 3 passos | 🟢 |
| `src/features/requisitions/client.ts` | `updateRequisitionClient` | 🟢 |
| `src/features/requisitions/api.ts` | `updateRequisition` | 🟢 |
| `src/features/pdf/template.ts` | Rótulo `M4: "Manutenção"` (`:46`) e dump genérico | 🟡 |
| `src/components/ui/stepper.tsx` | `Stepper` (só navega para trás) | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P8 — Corrigir.** Com urgência `URGENT` (inclusive a elevada por 'Máquina parada'), M4 passa a disparar o aviso urgente ao gestor (`GESTOR_URGENT`).
