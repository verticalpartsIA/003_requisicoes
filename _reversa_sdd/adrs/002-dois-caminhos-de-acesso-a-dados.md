# ADR-002 — Dois caminhos de acesso a dados: browser com RLS e server function com service-role

- **Status:** Aceita (com dívida)
- **Data aproximada:** 2026-05-01 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Parte das operações precisa de privilégios que o usuário não tem (ações de admin, formulário público do M7, integrações externas); o resto é operação do usuário logado.

## Decisão
Padrão A: `supabaseBrowser` (sessão do usuário, RLS) para o fluxo normal. Padrão B: `createServerFn` + `supabaseRest()` com a service-role para operações controladas. Em B, a identidade vem de `verifyAccessToken` (GoTrue), nunca do corpo da requisição.

## Evidências
CLAUDE.md; relatório 2026-09-18 (escalonamento de privilégio) e commit 393f9cc; `lib/server-auth.ts`; `lib/supabase-rest.ts`.

## Consequências
Cada função B precisa autenticar por conta própria. O relatório de 18/09 corrigiu admin, gestor, `deleteRequisition`, analytics e logs, mas **24 de 40** funções ainda não verificam sessão (ver `code-analysis.md` §10 e `permissions.md` §4). Várias gravações multi-passo no browser não são transacionais (ADR-005 é a exceção).
