# Experimento: Rust/WASM no cálculo de total da cotação

**Data:** 2026-12-04 · **Branch:** `claude/rust-wasm-quote-total` (sobre o PR #138)

## Pergunta
Dá para usar Rust no app sem mexer no build/deploy da Hostinger compartilhada?

## Resposta curta
Sim, com o binário **pré-compilado e commitado**. A Hostinger só serve o app
Node (Web/Cloud não documentam Rust; NPROC compartilhado já derrubou o esbuild
em 18/08), então não há `cargo` no build.

## O que foi feito
- `rust/quote-total/`: `line_total(unit_cents, qty_milli)` em i128, arredonda ao
  centavo (metade afasta do zero). 5 testes `cargo test`.
- `rust/build-wasm.mjs`: compila (`wasm32-unknown-unknown`) e gera
  `src/lib/quote-total-wasm.generated.ts` com o `.wasm` (1,7 KB) em base64.
  Sem plugin de Vite; carrega síncrono no SSR (Buffer) e no navegador (atob).
- `src/lib/quote-total.ts::unitToTotal` usa o WASM e **cai no JS** se
  `WebAssembly` falhar (nunca derruba a cotação).

## Verificado
- `npm run build` empacota o WASM nos chunks de cliente e servidor do `quoting`.
- Caminho do navegador (`atob`) testado em Node; 10 testes do módulo, 175 no total.
- O WASM bate com referência exata em BigInt em 20 mil combinações.

## Achado
O JS com `Number` diverge do cálculo exato quando o produto cai em meio
centavo com quantidade fracionada (ex.: R$ 1,69 × 2,5 = 4,225 → JS 4,22, exato
4,23; R$ 1.533,75 × 38,004 → JS 58.288,63, exato 58.288,64). Raro (centavos), mas
real; com quantidade inteira nunca divergiu.

## NÃO verificado
- Navegador real (Chrome/Safari) — só Node.
- Deploy na Hostinger com o WASM; Edge Functions do Supabase (Deno).
- Ganho de desempenho: este cálculo é trivial; o experimento prova a
  viabilidade da cadeia, não velocidade. Sincronização Omie provavelmente é
  limitada por rede, não por CPU — medir antes.

## Custo de manter
Mudou o Rust → rodar `node rust/build-wasm.mjs` e commitar o `.generated.ts`.
Requer `rustup target add wasm32-unknown-unknown`.
