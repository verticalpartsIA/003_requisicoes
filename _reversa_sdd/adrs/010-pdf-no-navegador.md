# ADR-010 — PDF gerado no navegador (html2canvas-pro + jsPDF)

- **Status:** Aceita
- **Data aproximada:** 2026-07-06 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
A geração por serviço externo (reportgen.io) exigia chave, falhava com imagens grandes e dependia de terceiro.

## Decisão
`buildHtml()` monta HTML por módulo; renderizado em iframe oculto, rasterizado e enviado ao bucket `requisition-pdfs`. M7 tem template próprio.

## Evidências
Commit bb669bb (remove reportgen.io); commits 834bbdb/804f3d3 (imagens em Base64); relatórios 2026-08-18.

## Consequências
Blocos manuais por módulo (M1/M2/M5/M6) divergem das rotas; M3/M4 usam dump genérico. Já houve PDF do M2 sem dados (#81).
