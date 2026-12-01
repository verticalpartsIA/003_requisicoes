# requisicoes-m3-servicos

> Spec `requirements.md` da unit **M3 — Serviços**.
> Fonte principal: `src/routes/services.tsx` (797 linhas). Edição: `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M3 é o módulo em que o colaborador pede a **contratação de um serviço terceirizado** (consultoria, manutenção, projeto, auditoria, limpeza, TI, jurídico ou outro). O pedido descreve o serviço, o escopo, os entregáveis, os **marcos de pagamento** (percentuais que somam 100%) e o prazo. Vira uma `requisitions` com `module = 'M3'`, status inicial `GESTOR`, e segue o fluxo V2–V5. 🟢

Diferenças em relação a M1 e M2: a urgência é **escolhida pelo usuário** (não calculada); não há foto, documento nem upload; não há linhas em `requisition_items`; o wizard tem 3 passos e **não tem passo de Revisão**. 🟢

## Responsabilidades

- Wizard em 3 passos: **Serviço → Escopo → Prazo**. 🟢 (`services.tsx:67`)
- Coletar dados do serviço, escopo, entregáveis, critério de medição, local de execução e marcos de pagamento. 🟢
- Aceitar um preço pré-negociado opcional. 🟢
- Gravar `module_data` em `requisitions` e o evento `REQUISITION_CREATED` em `audit_logs`, a partir da própria rota. 🟢
- Permitir **editar** um ticket reaberto e **duplicar** um existente (sem copiar o prazo). 🟢
- Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`). 🟢
- Persistir rascunho do wizard em `sessionStorage` (`vpreq_m3`). 🟢

## Regras de Negócio

- **RN-01** — Toda requisição M3 nasce com `status = 'GESTOR'`. 🟢 (`services.tsx:410`)
- **RN-02** — A urgência é **escolhida** pelo usuário entre `LOW`, `MEDIUM`, `HIGH` e `URGENT`, e é obrigatória. Não há cálculo automático nem escalonamento `GESTOR_URGENT` em M3, mesmo com `URGENT`. 🟢 (`:60`, `:338`, `:438-455`)
- **RN-03** — Nome do serviço: obrigatório, de 5 a 200 caracteres. 🟢 (`:303`, `:530`)
- **RN-04** — Tipo de serviço obrigatório: `CONSULTORIA`, `MANUTENCAO`, `PROJETO`, `AUDITORIA`, `LIMPEZA`, `TI`, `JURIDICO`, `OUTRO`. 🟢 (`:49-58`, `:307`)
- **RN-05** — Descrição: obrigatória, de 20 a 1000 caracteres. 🟢 (`:311`, `:556`)
- **RN-06** — Escopo do trabalho: obrigatório, de 10 a 1000 caracteres. 🟢 (`:317`, `:587`)
- **RN-07** — Entregáveis (até 500), critério de medição (até 300) e local de execução são **opcionais**. O local não tem `maxLength`. 🟢 (`:598`, `:607`, `:625`)
- **RN-08** — Marcos de pagamento: cada marco tem descrição (até 200) e percentual. Todas as descrições devem estar preenchidas e a soma dos percentuais deve ser **exatamente 100**. 🟢 (`:321-331`)
- **RN-09** — Há entre 1 e 5 marcos. O botão "Adicionar Marco" some ao chegar em 5; remover só aparece com mais de 1. O estado inicial é 1 marco de 100%. Logo, na prática, **ao menos um marco é obrigatório**, apesar de o rótulo não ter asterisco e de o código gravar `null` quando a lista é vazia (`milestones.length > 0 ? milestones : null`), o que não ocorre pela UI. 🟢 (`:122`, `:678`, `:371`)
- **RN-10** — O percentual de cada marco é limitado a 0–100 só por atributos HTML (`min`/`max`); o código **não** valida nem recorta. Um marco de 150% e outro de −50% somam 100 e passam. 🟡 (`:655-661`, `:269`)
- **RN-11** — Um marco novo entra com percentual 0; o usuário precisa ajustar para a soma fechar. 🟢 (`:272`)
- **RN-12** — Preço pré-negociado: opcional, texto convertido por `parseBRLNumber`; vira `number` ou `null`. 🟢 (`:370`)
- **RN-13** — Prazo desejado: obrigatório. O calendário bloqueia datas anteriores a **hoje + 3 dias** (`minDate`). Esse limite é só de interface; `validateStep` só verifica se há data. 🟢 (`:334`, `:466`, `:715`)
- **RN-14** — Justificativa: obrigatória, de 10 a 500 caracteres. 🟢 (`:342`, `:761`)
- **RN-15** — Título: `"<nome do serviço> (<rótulo do tipo>)"`, por exemplo `Consultoria ERP Financeiro (Consultoria)`. A `description` recebe a descrição do serviço. 🟢 (`:363`)
- **RN-16** — `desired_date` = prazo (`YYYY-MM-DD`). 🟢 (`:404`)
- **RN-17** — Ao editar ou duplicar, o nome do serviço é recuperado do título cortando no **último** `" ("`. Se o título não tiver parêntese, usa-se o título inteiro. 🟢 (`:204-206`)
- **RN-18** — Duplicar copia tudo menos o prazo (que fica em branco); mostra `toast.info` com o ticket de origem. 🟢 (`:194-198`, `:217-221`)
- **RN-19** — Editar usa `updateRequisition` (servidor): incrementa `edition`, regra de reabertura para `ABERTO` (ver unit M1, RN-17). A sincronia de itens é só de M1; em M3 não há itens a sincronizar. 🟢
- **RN-20** — Falha ao gravar `audit_logs` na criação só gera `console.warn`. Se a busca do ticket recém-criado não achar nada, **a auditoria é pulada** e o toast mostra ticket vazio. 🟢 (`:425-437`)
- **RN-21** — Os campos `pre_negotiated_price` e `milestones` **não são lidos por nenhum outro ponto do código-fonte** (busca em `src/`, exceto a própria rota). Só reaparecem no PDF, e M3 cai no dump genérico `Object.entries(moduleData)`. 🟢 (busca) 🟡 (conclusão sobre o PDF, vem do `code-analysis.md`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Informar nome, tipo e descrição do serviço (passo 1) | Must | RN-03, RN-04 e RN-05 |
| RF-02 | Informar escopo, entregáveis, critério de medição e local (passo 2) | Must (escopo) / Could (demais) | RN-06 e RN-07 |
| RF-03 | Definir de 1 a 5 marcos de pagamento somando 100% | Must | RN-08, RN-09 e RN-11; total exibido na tela |
| RF-04 | Informar preço pré-negociado opcional | Could | RN-12 |
| RF-05 | Definir prazo, urgência e justificativa (passo 3) | Must | RN-13, RN-02 e RN-14 |
| RF-06 | Criar a requisição M3 com status `GESTOR` | Must | Linha em `requisitions`, `module = M3`, título conforme RN-15 |
| RF-07 | Gravar `REQUISITION_CREATED` em `audit_logs` | Must | Evento com `new_status = GESTOR` e `details { module: M3, urgency }` |
| RF-08 | Notificar VP Click `V1` e WhatsApp `LIDER_CIENCIA` | Should | Falha de notificação não desfaz a criação |
| RF-09 | Editar ticket reaberto com ordinal da edição | Must | `edition` sobe; vai para `/logs` |
| RF-10 | Duplicar ticket sem copiar o prazo | Should | RN-18 |
| RF-11 | Salvar e restaurar rascunho | Could | Reabrir restaura passo e campos |
| RF-12 | Listar as últimas requisições M3 | Must | `loadTickets` ordenado por criação |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS) | `services.tsx:398` | 🟢 |
| Segurança | A **edição** usa server function com service-role e sem token de sessão (igual M1 e M2) | `api.ts:12-27` | 🔴 |
| Integridade | O `INSERT` e o `SELECT` do ticket são separados (comentário: "para não acionar policy de SELECT durante INSERT"), sem transação | `services.tsx:415` | 🟢 |
| Resiliência | Notificações fire-and-forget (`.catch(console.warn)`) | `services.tsx:438-455` | 🟢 |
| Usabilidade | Rascunho em `sessionStorage`; erro por campo (`stepAttempted`) | `services.tsx:151-175`, `:227-267` | 🟢 |
| Privacidade | M3 não coleta documentos pessoais nem fotos | `services.tsx` (sem upload) | 🟢 |

> Inferido a partir do código. Validar com a equipe de operações.

## Critérios de Aceitação

```gherkin
Cenário: Criar requisição de serviço
  Dado um nome de serviço com 5+ caracteres, tipo "Consultoria" e descrição com 20+ caracteres
  E escopo com 10+ caracteres e 1 marco de 100% com descrição
  E prazo daqui a 10 dias, urgência "Média" e justificativa com 10+ caracteres
  Quando o usuário envia
  Então é criada uma requisição M3 com status "GESTOR"
  E o título é "<nome> (Consultoria)"
  E é gravado o evento REQUISITION_CREATED

Cenário: Marcos que não somam 100%
  Dado 2 marcos de 40% e 40%
  Quando o usuário tenta avançar do passo "Escopo"
  Então vê "A soma dos percentuais dos marcos deve ser 100% (atual: 80%)." e não avança

Cenário: Marco sem descrição
  Dado um marco com descrição vazia
  Quando o usuário tenta avançar
  Então vê "Preencha a descrição de todos os marcos."

Cenário: Limite de marcos
  Dado 5 marcos cadastrados
  Então o botão "Adicionar Marco" não é exibido

Cenário: Prazo mínimo
  Quando o usuário abre o calendário do prazo
  Então datas anteriores a hoje + 3 dias estão desabilitadas

Cenário: Urgência escolhida
  Dado que o usuário escolheu "Urgente"
  Quando envia
  Então a requisição é criada com urgência "URGENT"
  E nenhuma notificação GESTOR_URGENT é disparada

Cenário: Duplicar serviço
  Dado um ticket M3 existente com título "Pintura (fachada) (Limpeza)"
  Quando o usuário duplica
  Então o nome vira "Pintura (fachada)", o tipo é copiado e o prazo fica em branco

Cenário: Soma 100% por truque
  Dado um marco de 150% e outro de -50%
  Quando o usuário avança
  Então o sistema aceita (comportamento atual, ver RN-10)
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar M3 `GESTOR` | Must | Entrada do fluxo de serviços |
| Marcos de pagamento somando 100% | Must | Regra de negócio explícita e bloqueante |
| Escopo, prazo, urgência e justificativa | Must | Campos obrigatórios |
| `REQUISITION_CREATED` | Must | Rastro do ciclo (ver ressalva sobre gravação no cliente) |
| Edição de ticket reaberto | Must | Único caminho de reenvio após devolução |
| Duplicar | Should | Atalho |
| Notificações | Should | Não bloqueiam |
| Preço pré-negociado, entregáveis, critério e local | Could | Opcionais e sem consumo posterior identificado |
| Rascunho | Could | Conveniência |

> Prioridade inferida por posição na cadeia e pelas regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Uso de `milestones` e `pre_negotiated_price`:** nenhum código lê esses campos fora da rota. Quem os consome? Cotador, aprovador e Compra enxergam isso? Se não, os marcos são apenas informativos.
2. **Urgência sem regra:** em M2 a urgência é calculada e escalona o aprovador. Em M3 qualquer pessoa pode marcar `URGENT` sem consequência extra. Intencional?
3. **Percentual do marco:** validar faixa 0–100 e valores inteiros? Hoje só os atributos HTML limitam (RN-10).
4. **Prazo mínimo de 3 dias:** é regra de negócio ou só conveniência de interface? Não é revalidada no envio nem na edição.
5. **Autorização da edição:** igual ao M1 (`updateRequisition` sem token).
6. **Passo de Revisão:** M3 não tem tela de conferência, ao contrário de M1 e M2. Intencional?
7. **Auditoria no cliente:** igual ao M2.
8. **Testes:** não há teste de rota para M3 em `src/routes/__tests__`. 🔴
9. **Cobertura:** a unit está `partial`. Lidos: lógica, validações, criação, edição e duplicação. Não lidos linha a linha: render do passo "Prazo" e o rascunho (`services.tsx:151-175`, `:227-267`).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/services.tsx` | `ServicesPage`, `validateStep`, `handleSubmit`, `loadTickets`, efeito de edição/duplicação, marcos | 🟢 |
| `src/routes/services.tsx` | Render dos passos 1 a 3 e rascunho | 🟡 |
| `src/lib/number.ts` | `parseBRLNumber` | 🟡 (assinatura lida; corpo só em parte) |
| `src/lib/utils.ts` | `parseLocalDate` | 🟢 |
| `src/features/requisitions/client.ts` | `updateRequisitionClient` | 🟢 |
| `src/features/requisitions/api.ts` | `updateRequisition` | 🟢 |
| `src/features/pdf/template.ts` | Rótulo `M3: "Serviço"` e dump genérico | 🟡 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P8 — Corrigir.** Com urgência `URGENT`, M3 passa a disparar o aviso urgente ao gestor (`GESTOR_URGENT`).
