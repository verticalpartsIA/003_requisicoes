# Plano de Exploração — 01_VP_Requisicoes

> Criado pelo Reversa em 2026-11-29
> Marque cada tarefa com ✅ quando concluída.
> Você pode editar este plano antes de iniciar: adicione, remova ou reordene tarefas conforme necessário.

---

## Fase 1: Reconhecimento 🔍

- [x] ✅ **Scout** — Mapeamento de estrutura de pastas e tecnologias
- [x] ✅ **Scout** — Análise de dependências e gerenciadores de pacotes
- [x] ✅ **Scout** — Identificação de entry points, CI/CD e configurações

## Decisão de organização das specs 🗂️

> Entre o Scout e o Arqueólogo, o Reversa pergunta como você quer organizar as specs (por módulo, caso de uso, endpoint, híbrida, por features ou customizada). A escolha fica persistida em `.reversa/config.toml` na seção `[specs]` e não será reperguntada em execuções futuras. Para reapresentar o menu, remova manualmente a seção.

## Fase 2: Escavação 🏗️

> O Reversa preenche esta seção com os módulos reais após o Scout concluir o reconhecimento.

- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m1-produtos`
- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m2-viagens`
- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m3-servicos`
- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m4-manutencao`
- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m5-frete`
- [x] ✅ **Arqueólogo** — Análise da feature `requisicoes-m6-locacao`
- [x] ✅ **Arqueólogo** — Análise da feature `quadro-comando-m7`
- [x] ✅ **Arqueólogo** — Análise da feature `cotacao`
- [x] ✅ **Arqueólogo** — Análise da feature `aprovacao`
- [x] ✅ **Arqueólogo** — Análise da feature `compra`
- [x] ✅ **Arqueólogo** — Análise da feature `recebimento`
- [x] ✅ **Arqueólogo** — Análise da feature `autenticacao-e-papeis`
- [x] ✅ **Arqueólogo** — Análise da feature `administracao`
- [x] ✅ **Arqueólogo** — Análise da feature `gestor-departamento`
- [x] ✅ **Arqueólogo** — Análise da feature `analytics`
- [x] ✅ **Arqueólogo** — Análise da feature `auditoria-e-logs`
- [x] ✅ **Arqueólogo** — Análise da feature `movimentacoes`
- [x] ✅ **Arqueólogo** — Análise da feature `estoque-omie`
- [x] ✅ **Arqueólogo** — Análise da feature `whatsapp-sla-links-rapidos`
- [x] ✅ **Arqueólogo** — Análise da feature `pdf`
- [x] ✅ **Arqueólogo** — Análise da feature `vpclick`
- [x] ✅ **Arqueólogo** — Análise da feature `central-eventos`
- [x] ✅ **Arqueólogo** — Análise da feature `deploy-e-build`

## Fase 3: Interpretação 🧠

- [x] ✅ **Detetive** — Arqueologia Git e ADRs retroativos
- [x] ✅ **Detetive** — Regras de negócio implícitas e máquinas de estado
- [x] ✅ **Detetive** — Matriz de permissões (RBAC/ACL)
- [x] ✅ **Arquiteto** — Diagramas C4 (Contexto, Containers, Componentes)
- [x] ✅ **Arquiteto** — ERD completo e integrações externas
- [x] ✅ **Arquiteto** — Spec Impact Matrix

## Fase 4: Geração 📝

- [x] ✅ **Redator** — Specs SDD por componente (69/69 arquivos)
- [x] ✅ **Redator** — OpenAPI (`openapi/server-functions.yaml`)
- [x] ✅ **Redator** — User Stories (`user-stories/01` a `06`)
- [x] ✅ **Redator** — Code/Spec Matrix (`traceability/code-spec-matrix.md`)
- [x] ✅ **Redator** — Unit `dashboard` (criada na Revisão, P12)

## Fase 5: Revisão ✅

- [x] ✅ **Revisor** — Revisão cruzada de specs (revisão própria; Codex dispensado pelo usuário)
- [x] ✅ **Revisor** — Resolução de lacunas com o usuário (15 perguntas; P15 e autoaprovação seguem 🔴)
- [x] ✅ **Revisor** — Relatório de confiança final (82%)

---

## Agentes Independentes

> Execute estes agentes quando os recursos estiverem disponíveis — podem rodar em qualquer fase.

- [ ] **Visor** — Análise de interface via screenshots
- [ ] **Data Master** — Análise completa do banco de dados
- [ ] **Design System** — Extração de tokens de design
- [ ] **Tracer** — Análise dinâmica (requer sistema acessível)

---

## Próximo passo

Após o Time de Descoberta concluir e o `_reversa_sdd/` estar populado, você pode disparar um dos fluxos seguintes:

- `/reversa-migrate`: orquestrador do **Time de Migração** (Paradigm Advisor → Curator → Strategist → Designer → Screen Translator → Inspector). Gera as specs do sistema novo. Saída em `_reversa_sdd/migration/` e `_reversa_sdd/screens/`.
- `/reversa-reconstructor`: gera plano bottom-up para reimplementar o software a partir das specs do legado (uma tarefa por sessão).
