# ADRs retroativos — VPRequisições

Gerados pelo Detetive a partir do Git (329 commits, 2025-01 → 2026-11-11), dos relatórios em `docs/reports/` e do código.

| # | Decisão | Status | Confiança |
|---|---|---|---|
| 001 | [Stack: TanStack Start + Supabase, servido por Node/Passenger na Hostinger](001-stack-tanstack-start-supabase-hostinger.md) | Aceita | 🟢 |
| 002 | [Dois caminhos de acesso a dados: browser com RLS e server function com service-role](002-dois-caminhos-de-acesso-a-dados.md) | Aceita (com dívida) | 🟢 |
| 003 | [Etapa GESTOR (ciência) antes de qualquer alçada financeira](003-etapa-gestor-ciencia-previa.md) | Aceita | 🟢 |
| 004 | [Alçadas de aprovação por faixa de valor, configuráveis pelo admin](004-alcadas-por-valor-configuraveis.md) | Aceita | 🟢 |
| 005 | [Decisão de aprovação por item numa única transação (RPC)](005-decisao-por-item-atomica-via-rpc.md) | Aceita | 🟢 |
| 006 | [Link de aprovação rápida por WhatsApp (sem login, uso único)](006-link-de-aprovacao-rapida.md) | Aceita | 🟢 |
| 007 | [SLA calculado no Postgres e publicação na Central de Eventos em modo sombra](007-sla-no-postgres-e-central-de-eventos.md) | Em validação | 🟢 |
| 008 | [`audit_logs` como linha do tempo, fonte do SLA e do critério de reabertura](008-audit-logs-como-fonte-de-estado-e-tempo.md) | Aceita (frágil) | 🟢 |
| 009 | [SSO com o portal vpsistema via `sso-proxy` e fluxo implícito](009-sso-do-portal-por-sso-proxy.md) | Aceita | 🟢 |
| 010 | [PDF gerado no navegador (html2canvas-pro + jsPDF)](010-pdf-no-navegador.md) | Aceita | 🟢 |
| 011 | [M7 (Quadro de Comando) separado, com formulário público por token](011-m7-formulario-publico-por-token.md) | Aceita | 🟡 |
| 012 | [Papéis `cotador` e `expedicao` separados de `comprador`/`almoxarife`](012-papeis-cotador-e-expedicao.md) | Aceita | 🟢 |
| 013 | [Sugestão de compra do Omie: cobertura 90 d + lead time, arredondamento para cima e lote com confiança](013-sugestao-de-compra-omie-com-confianca-estatistica.md) | Aceita | 🟢 |
| 014 | [Correção de preço depois da aprovação reabre a aprovação](014-correcao-de-preco-pos-aprovacao.md) | Aceita | 🟢 |
| 015 | [Build resiliente: backup/restore de `dist/` e limites de paralelismo](015-build-resiliente-na-hospedagem-compartilhada.md) | Aceita | 🟢 |
| 016 | [Migrações aplicadas direto no banco, fora de `database/`](016-migracoes-aplicadas-direto-em-producao.md) | Observada (risco) | 🟡 |
