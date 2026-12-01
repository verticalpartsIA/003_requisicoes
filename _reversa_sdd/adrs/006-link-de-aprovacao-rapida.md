# ADR-006 — Link de aprovação rápida por WhatsApp (sem login, uso único)

- **Status:** Aceita
- **Data aproximada:** 2026-09-30 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
O aprovador (diretoria) vive em reunião e precisa aprovar pelo celular sem senha.

## Decisão
Token de 32 bytes aleatórios; só o hash SHA-256 no banco; amarrado a uma aprovação e a um aprovador; uso único; validade 4 h → **24 h** (migração 038, out/2026); decisão por RPC `SECURITY DEFINER` revalidando alçada; decisão sempre do ticket inteiro.

## Evidências
Commits bb8dcc3, d81062c, 26667b6; migrações 036 e 038; relatório 2026-10-15.

## Consequências
Quem tem o link aprova dinheiro até expirar; WhatsApp encaminhável amplia o risco. Aprovação parcial exige o fluxo logado.
