# Relatório de Confiança — 01_VP_Requisicoes

> Gerado pelo Revisor em 2026-11-29. Modo de revisão: **sozinho** (sem Codex), `doc_level = completo`.

## Como ler os números

As contagens abaixo são de **marcas** 🟢/🟡/🔴 nos três arquivos de cada unit (`requirements.md`, `design.md`, `tasks.md`), sem a legenda e sem a seção "Decisões da Revisão". É um indicador aproximado: uma afirmação citada em mais de um arquivo conta mais de uma vez, e uma marca 🔴 numa lista de lacunas pesa o mesmo que 🔴 num requisito. **Não são afirmações independentes.**

## Resumo Geral

| Nível | Quantidade | Percentual |
|-------|-----------:|-----------:|
| 🟢 CONFIRMADO | 3241 | 72% |
| 🟡 INFERIDO | 896 | 20% |
| 🔴 LACUNA | 358 | 8% |
| **Total** | **4495** | 100% |

**Confiança geral: 82%** (🟢 + metade dos 🟡).

> As marcas 🔴 dentro de cada unit **não foram reescritas** depois das respostas do usuário. Cada unit afetada ganhou uma seção "Decisões da Revisão" no fim de `requirements.md` e de `tasks.md`, que **prevalece** sobre a lacuna original. Por isso o número acima ainda conta lacunas já resolvidas por decisão.

## Por Spec

| Spec | 🟢 | 🟡 | 🔴 | Confiança |
|------|---:|---:|---:|----------:|
| `administracao/` | 155 | 40 | 19 | 82% |
| `analytics/` | 139 | 37 | 19 | 81% |
| `aprovacao/` | 155 | 45 | 15 | 83% |
| `auditoria-e-logs/` | 148 | 43 | 17 | 81% |
| `autenticacao-e-papeis/` | 170 | 36 | 19 | 84% |
| `central-eventos/` | 122 | 30 | 16 | 82% |
| `compra/` | 125 | 30 | 14 | 83% |
| `cotacao/` | 178 | 60 | 12 | 83% |
| `dashboard/` | 74 | 17 | 9 | 82% |
| `deploy-e-build/` | 151 | 32 | 16 | 84% |
| `estoque-omie/` | 155 | 49 | 19 | 80% |
| `gestor-departamento/` | 116 | 28 | 19 | 80% |
| `movimentacoes/` | 151 | 52 | 20 | 79% |
| `pdf/` | 120 | 39 | 11 | 82% |
| `quadro-comando-m7/` | 172 | 54 | 17 | 82% |
| `recebimento/` | 141 | 34 | 18 | 82% |
| `requisicoes-m1-produtos/` | 89 | 26 | 11 | 81% |
| `requisicoes-m2-viagens/` | 113 | 30 | 15 | 81% |
| `requisicoes-m3-servicos/` | 102 | 28 | 10 | 83% |
| `requisicoes-m4-manutencao/` | 102 | 23 | 12 | 83% |
| `requisicoes-m5-frete/` | 151 | 40 | 12 | 84% |
| `requisicoes-m6-locacao/` | 136 | 49 | 11 | 82% |
| `vpclick/` | 107 | 31 | 14 | 81% |
| `whatsapp-sla-links-rapidos/` | 169 | 43 | 13 | 85% |

## Resultado das 15 perguntas

| # | Tema | Resposta | Efeito |
|---|------|----------|--------|
| P1 | Funções de servidor sem verificação (25 de 42) | Corrigir | Tarefa TR em cotacao, aprovacao, compra, recebimento, requisicoes-m1, quadro-comando-m7, whatsapp, vpclick, estoque-omie e dashboard |
| P2 | Pilha de erro no 500 | Corrigir | `deploy-e-build` T-20 decidida |
| P3 | Link rápido: tier maior, admin e autoaprovação | Corrigir (parcial) + 🔴 | Destinatários ampliados; **autoaprovação segue 🔴**; interpretação do Revisor a confirmar |
| P4 | Acesso aberto (M7 e `requisition_items`) | Intencional | Registrado como decisão |
| P5 | Gravações sem transação | Intencional | Risco aceito, registrado |
| P6 | Compra e recibo sobrescritos | Corrigir | Histórico por ocorrência e zerar marcações; interpretação do Revisor a confirmar |
| P7 | Critério de vitória da cotação | Corrigir | Passa a decidir o vencedor; RF-13 de Won't para Must |
| P8 | Aviso urgente só na viagem | Corrigir | Estender a M3 e M4 |
| P9 | Painel de admin: proteções e auditoria | Corrigir (parcial) | Auditar ações; proteções mantidas; interpretação do Revisor a confirmar |
| P10 | Limites e aprovador não reprocessam o existente | Corrigir (parcial) | Só corrigir a mensagem de sucesso |
| P11 | Avisos de recebimento | Corrigir | Mensagem por conformidade; avisar almoxarifes |
| P12 | Dashboard sem unit | Gerar | Unit `dashboard` criada (3 arquivos) |
| P13 | Dois deploys e SSH por senha | Intencional | Registrado; T-21, T-23 e T-24 ficam opcionais |
| P14 | M7: ligação, exclusão e validação | Intencional | M7 continua isolado, registrado |
| P15 | Chave padrão e aviso de SLA | Investigar | **Permanece 🔴** |

**Resumo:** 14 de 15 perguntas receberam uma decisão (4 intencionais, 9 de correção ou geração, 1 de geração de spec); 1 permanece 🔴 (P15) e a autoaprovação do link rápido (parte da P3) também. Três respostas vieram com opções contraditórias (P3, P6, P9); a interpretação adotada está em `questions.md` e deve ser confirmada.

## Lacunas Pendentes 🔴

### Sem resposta do usuário
- **Chave padrão do gateway Evolution e envio do aviso de SLA (P15)** — não se sabe se a chave padrão do código ainda vale em produção, nem se a função SQL do SLA está com a chave preenchida e enviando. Unit: `whatsapp-sla-links-rapidos`, `quadro-comando-m7`. Sugestão: conferir `whatsapp_notification_log` e a chave em produção. Pergunta: `questions.md#pergunta-15`.
- **Autoaprovação pelo link rápido (parte da P3)** — a função `quick_decide_approval` não bloqueia o aprovador de aprovar o que ele mesmo solicitou. Unit: `aprovacao`, `whatsapp-sla-links-rapidos`. Pergunta: `questions.md#pergunta-3`.

### Lacunas das units fora das 15 perguntas
As demais lacunas 🔴 estão listadas por unit em `gaps.md` (índice gerado a partir da seção "Lacunas" de cada `requirements.md`).

## Revisão por unit (o que foi conferido)

| Verificação | Resultado |
|-------------|-----------|
| As 24 units têm `requirements.md`, `design.md` e `tasks.md` | ✅ sim |
| Arquivos de código citados existem | ✅ todos os caminhos de código existem (os "inexistentes" eram nomes de specs, artefatos de build ou caminhos abreviados como `015.sql`) |
| Linhas citadas (`arquivo:linha`) existem | ⚠️ 1 erro: `lib/csv.ts:8-17` (arquivo tem 16 linhas); corrigido para `7-15` |
| Textos entre aspas das regras existem no código | ✅ amostra conferida (mensagens de erro, rótulos, avisos); só diferiram placeholders e exemplos |
| Valores-chave conferidos no código | ✅ limites 1500/3500; SLA 4 h, 168 h e 20 h; Central de Eventos 8 tentativas e 15 000 ms; V5 padrão só em M1; urgência de M2 (<5 dias, >7 dias) |
| Consistência entre units (limites, prazos, papéis) | ✅ sem contradição achada (limites 1.500/3.500 e sete papéis coerentes) |
| Units que deveriam existir | ⚠️ `dashboard` faltava; criada |

## Histórico de Reclassificações

| De | Para | Afirmação | Evidência |
|----|------|-----------|-----------|
| 🟢 | 🟢 corrigido | `deploy-e-build`: "`version-check` sem teste" | `src/lib/__tests__/version-check.test.ts` existe (cobre `clearSiteCacheAndReload`, 3 casos) |
| 🟢 | 🟢 corrigido | `vpclick`: workspace "VP REQUISIÇÕES" | código usa "VP REQUISICOES" (sem acento) e casa por `VPREQUISIC` (`vpclick/server.ts:34`) |
| 🟢 | 🟢 corrigido | `movimentacoes`: `lib/csv.ts:8-17` | arquivo tem 16 linhas; funções em `:7-15` |
| 🟡 | 🟢 | `openapi`: validador de `gestorApprove`/`gestorReject` e schema de `createProductRequisition` | lidos por inteiro (`gestor/api.ts:237-290`, `requisitions/api.ts:167-180`) |
| 🟢 | 🟢 corrigido | `openapi`/chat: "14 funções verificam `accessToken`" | são 11 com `accessToken`, 6 com token de link e 25 sem verificação (total 42) |
| 🟢 | 🟡 | matriz: `tickets-table.tsx` como "tabela do Dashboard" | é usado por M1 a M6 (`freight`, `maintenance`, `products`, `rental`, `services`, `trips`); não pelo Dashboard |
| 🔴 | 🟢 | `getDashboardData` "roda sem verificação" | confirmado e **sem nenhum chamador**: código morto |
| 🔴 | 🟢 (decisão) | P1, P2, P4 a P14 | respostas do usuário (ver tabela acima) |

## Recomendações

- [ ] **Segurança primeiro:** a decisão P1 (verificar token e papel em 25 funções) e a P2 (500 sem pilha) têm o maior efeito; as tarefas TR estão nos `tasks.md` de cada unit.
- [ ] **Investigar P15 antes de qualquer coisa:** conferir em produção se a chave padrão do gateway ainda vale e se o aviso de SLA envia.
- [ ] **Confirmar as 3 interpretações** (P3, P6, P9) em `questions.md`.
- [ ] **Autoaprovação do link rápido** segue sem decisão.
- [ ] **`index.test.tsx` do Dashboard** não exercita a tela (confere constantes do próprio teste); substituir (TT-07 de `dashboard`).
- [ ] **Leitura incompleta:** o JSX das etapas 2 a 8 do formulário público do M7 e o fim de `pdf-template.ts` não foram lidos (ver `quadro-comando-m7`, lacuna 15).

## Limites desta revisão

- Revisão feita **sem revisão cruzada** (o usuário optou por não chamar o Codex).
- Conferi por script a existência de arquivos e linhas, e por amostragem os textos e valores; **não reli o código de cada afirmação 🟢**.
- Nenhuma tela foi executada. O comportamento descrito é o do código lido.
- As decisões "Corrigir" viraram **tarefas**; nenhum código do sistema foi alterado.
