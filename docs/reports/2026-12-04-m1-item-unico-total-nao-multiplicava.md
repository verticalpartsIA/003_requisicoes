# M1 com 1 item: total da cotação = valor unitário (regressão do 2026-09-21)

**Data:** 2026-12-04 · **Ticket:** M1-000340 (10 × R$ 34,99 saiu como R$ 34,99)

## Causa raiz

Não foi uma regressão de código: o fix de 2026-09-21
([relatório](2026-09-21-m1-fractioned-quote-quantity-bug.md)) cobriu só a
**cotação fracionada** (M1 com 2+ itens). Aquele relatório deixou
explicitamente o fluxo padrão "fora de escopo", assumindo que ele não tinha
quantidade por item. Mas M1 com **1 item** usa o fluxo padrão (3 fornecedores,
um preço por fornecedor, `travelItems` indefinido) e a quantidade existe em
`module_data.items[0].quantity`. O campo "Preço (R$)" ia direto para
`quotation_suppliers.price`, que Aprovação/alçada/Compra leem como **total**.

## Correção

- `src/lib/quote-total.ts` (novo, testado): `singleItemQuantity`,
  `unitToTotal` (arredonda a centavos), `totalToUnitText`, `formatBRL`.
- `src/routes/quoting.tsx`, fluxo padrão: com quantidade > 1 o campo vira
  "Valor unitário (R$)" com subtotal `qtd × unitário = total`; a
  multiplicação ocorre antes de persistir (fornecedores e propostas); ao
  reabrir, o total salvo é dividido de volta; o WhatsApp de aprovação
  recebe o total.
- Outros módulos (M3–M6) não têm quantidade → comportamento inalterado.

## Pendência de dados

Tickets M1 de item único com quantidade > 1 cotados antes desta correção
estão com total subestimado (e possivelmente alçada errada). Para M1-000340
use "Corrigir preço" (Cotação → pós-aprovação) se já passou da cotação.
Levantamento sugerido: `requisitions` M1 com `module_data->'items'` de 1
elemento e `quantity > 1` cujo `quotation_suppliers.price` vencedor seja igual
ao unitário.

## Rust

Não aplicado: o cálculo é uma multiplicação com arredondamento; levá-lo a
Rust/WASM exigiria toolchain no build da Hostinger, justamente o ponto frágil
documentado em `2026-08-18-deploy-outage-esbuild-envvars.md`.
