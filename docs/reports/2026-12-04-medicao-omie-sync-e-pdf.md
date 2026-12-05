# Medição: sincronização Omie e geração de PDF — Rust ajudaria?

**Data:** 2026-12-04 · Medido antes de reescrever qualquer coisa em Rust.

## Sincronização Omie (Edge Functions, projeto `vprequisicao`)

Fonte: `function_edge_logs` das últimas 24 h (`execution_time_ms`).

| Função | Execuções | Média | Mediana | Máx | Não-200 |
|---|---|---|---|---|---|
| sync-omie-stock | 38 | 87,2 s | 101,1 s | 107,1 s | 0 |
| sync-omie-sales-velocity | 1 | 64,1 s | — | — | 0 |
| sync-omie-purchase-orders | 1 | 15,0 s | — | — | 0 |

- `sync-omie-stock` mediana ≈ 101 s = o próprio orçamento `TEMPO_MAXIMO_MS = 100_000`.
  Ela não termina o trabalho: roda até o orçamento acabar e se re-encadeia (cursor).
- O código documenta ~9 s por página do Omie, chamadas **sequenciais obrigatórias**
  (o Omie recusa duas do mesmo método) e `sleep` de 3 s × tentativa em "consumo redundante".
- CPU da lógica por página (filter/map/JSON de 100 itens), micro-benchmark em Node:
  **0,07 ms** por página, contra ~9 000 ms de espera ≈ 0,001 %.

**Conclusão:** o tempo é espera de rede do Omie e rate limit. Rust não muda isso.
Ganhos reais seriam: menos páginas (sincronização incremental, se a API do Omie
permitir filtrar por data de alteração), ou mais capacidade de paginar por invocação
— nenhum deles depende de linguagem.

Não medido: duração total de um ciclo completo (inferência: ~3–4 execuções
encadeadas por ciclo); latência individual de cada chamada ao Omie (sem log por chamada).

## Geração de PDF (Chromium headless, mediana de 4 execuções, após aquecimento)

Harness com o `buildHtml` real e as mesmas etapas de `renderHtmlToPdfBlob`, ms:

| Itens M1 | buildHtml | layout iframe | espera fixa | html2canvas | JPEG (toDataURL) | jsPDF | total real |
|---|---|---|---|---|---|---|---|
| 1 | 0,4 | 1 | 300 | 135 | 88 | 10 | 554 |
| 5 | 0,6 | 1 | 300 | 150 | 80 | 11 | 560 |
| 15 | 0,4 | 1 | 300 | 174 | 105 | 15 | 620 |

- `buildHtml` (a parte em JS/TS): **< 1 ms**.
- `html2canvas` e a codificação JPEG são trabalho **nativo do navegador** (DOM e canvas);
  reescrever em Rust/WASM não os acelera.
- **A maior fatia (≈ 50–54 %) é a espera fixa de 300 ms** (`setTimeout`) "para imagens
  carregarem", paga mesmo quando o PDF não tem imagens.

**Conclusão:** Rust não é o gargalo. O ganho barato é sem Rust: pular a espera
quando não houver `<img>` (≈ −300 ms por PDF).

Ressalvas: máquina de teste (software rendering), não o PC do usuário; não inclui a
busca de dados no Supabase, o upload do PDF, nem o carregamento inicial dos ~1 MB de
`jspdf`/`html2canvas-pro` (dynamic import); sem imagens no fixture.

## Onde Rust faria sentido
Nenhum dos dois alvos. Rust/WASM compensa em CPU puro e pesado no cliente
(parsing/cálculo em lote de milhares de linhas); o experimento de totais em
centavos inteiros (branch `claude/rust-wasm-quote-total`) vale pela correção, não
pela velocidade.
