# ADR-011 — M7 (Quadro de Comando) separado, com formulário público por token

- **Status:** Aceita
- **Data aproximada:** 2026-07-23 (reconstruída pelo histórico do Git)
- **Confiança:** 🟡
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
O cliente final preenche dados técnicos do painel sem ter conta.

## Decisão
Tabelas próprias (`comando_*`), token gerado no banco, server functions públicas protegidas por token/expiração/status, anexos em bucket próprio, auditoria com IP e user-agent.

## Evidências
Migração 015; `features/comando`; commits a00aa2f, d0df22b; docs/m7-quadro-comando.

## Consequências
Superfície pública sem sessão: `enviarWhatsAppComando` não valida destinatário; o bucket `comando-anexos` não está em `database/`; upload em base64 de até 10 MB sem lista de tipos.
