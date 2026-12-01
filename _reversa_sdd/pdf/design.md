# pdf, Design Técnico

> Spec `design.md` da unit **PDF da requisição**: o COMO.
> Fontes lidas por inteiro: `src/features/pdf/client.ts`, `template.ts`, `__tests__/template.test.ts`, `database/012_requisition_pdfs_bucket.sql`. Não lido: `comando/pdf-template.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Funções exportadas

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `generateAndSaveRequisitionPdf` | `(ticketNumber: string)` | `Promise<GeneratedPdf>` | Lê, monta, rasteriza e grava. Usado por `movimentacoes.tsx`. 🟢 |
| `renderHtmlToPdfBlob` | `(html: string)` | `Promise<Blob>` | Reutilizada por `comando/pdf.ts` (PDF do M7). 🟢 |
| `buildHtml` | `(d: BuildInput)` | `string` | Função pura; HTML completo (`<!DOCTYPE html>`). 🟢 |
| `GeneratedPdf` | `{ blob: Blob; signedUrl: string }` | — | Arquivo para download e link de 1 h. 🟢 |
| `BuildInput` | `{ req, suppliers, winCriteria, approval, purchase, receipt, auditLogs, imageUrls }` | — | Tudo como `Record<string, unknown>` (sem tipos fortes). 🟢 |

Funções internas: `fetchRequisitionPdfData`, `signedImageUrl`, `uploadRequisitionPdf` (`client.ts`); `actionLabel` local com `STATUS_CHANGED → novo status` (`template.ts:8-13`). 🟢

### Constantes 🟢

| Constante | Valor | Onde |
|-----------|-------|------|
| `PDF_BUCKET` | `requisition-pdfs` | `client.ts:4` |
| `IMAGE_BUCKET` | `travel-docs` | `client.ts:5` |
| Validade de URL de foto | 300 s | `client.ts:9` |
| Validade do link do PDF | 3600 s | `client.ts:166` |
| `A4_WIDTH_PT` | 595,28 | `client.ts:103` |
| `RENDER_WIDTH_PX` | 794 | `client.ts:104` |
| Escala de rasterização | 2 | `client.ts:144` |
| Qualidade JPEG | 0,92 | `client.ts:149` |
| Espera para imagens | 300 ms | `client.ts:134` |
| Limite do balde / tipo | 10 MB / `application/pdf` | `database/012` |

### Entradas do `buildHtml` (de onde cada campo vem) 🟢

| Campo | Origem |
|-------|--------|
| `req` | `requisitions` (`select *`), com `module_data` |
| `suppliers` | `quotation_suppliers(*)` da cotação, vencedor primeiro |
| `winCriteria` | `quotations.win_criteria` |
| `approval` | última linha de `approvals` |
| `purchase`, `receipt` | `purchases`, `receipts` |
| `auditLogs` | `audit_logs` por ticket, crescente |
| `imageUrls` | chaves `item_<i>`, `photo`, `cargo`, `traveler_<i>` → URL assinada |

## Fluxo Principal

1. A tela chama `generateAndSaveRequisitionPdf(ticket)` ao escolher PDF na exportação. 🟢 (`movimentacoes.tsx:1343`)
2. `fetchRequisitionPdfData`: lê a requisição; em paralelo, cotação (+ fornecedores), última aprovação, compra, recebimento e trilha; ordena fornecedores; busca URLs assinadas das fotos (M1, M5, M2), uma a uma. 🟢
3. `buildHtml` monta o documento por concatenação de textos: cabeçalho, V1, seção do módulo (bloco por módulo ou genérico), V2 a V5, histórico, rodapé. 🟢
4. `renderHtmlToPdfBlob`: carrega `jspdf` e `html2canvas-pro` sob demanda e registra `window.html2canvas`; cria um iframe fora da tela com 794 px; escreve o HTML; espera `load` e 300 ms. 🟢
5. `html2canvas(doc.body, {useCORS, windowWidth, width, scale: 2})` gera o canvas. 🟢
6. Calcula a altura em pontos proporcional (`595,28 × altura ÷ largura`), cria o `jsPDF` com página sob medida e insere a imagem JPEG. 🟢
7. Remove o iframe (`finally`) e devolve o `Blob`. 🟢
8. `uploadRequisitionPdf`: grava `<ticket>.pdf` com `upsert`, cria URL assinada de 1 h e devolve. 🟢
9. A tela baixa o `Blob` por uma âncora temporária e mostra tamanho e validade. 🟢 (`movimentacoes.tsx:1344-1356`)

## Fluxos Alternativos

- **Ticket inexistente:** erro "Requisição <ticket> não encontrada."; nada é gerado. 🟢
- **Erro de leitura da requisição:** erro com a mensagem do banco. 🟢
- **Erro nas leituras secundárias:** ignorado; seção ausente. 🟢
- **Foto sem URL assinada:** omitida. 🟢
- **Foto que falha ao carregar no iframe:** a imagem sai quebrada ou ausente no PDF; a espera fixa de 300 ms pode terminar antes de a imagem carregar. 🟡
- **Sem área de renderização (`contentDocument` nulo):** erro "Não foi possível preparar a área de renderização do PDF." 🟢
- **Falha ao gravar no Storage:** "Falha ao salvar PDF no Supabase: …" (o download local já ocorreu? **não**: o `Blob` só é devolvido depois do envio, então a falha de envio **impede o download**). 🟢 (`client.ts:180-182`)
- **Falha ao criar o link:** "Falha ao gerar link do PDF: …". 🟢
- **Módulo sem bloco dedicado:** bloco genérico com chaves técnicas. 🟢
- **Status/condição fora do esperado:** aprovação mostra "Pendente"; recebimento mostra "Divergente". 🟢

## Dependências

- `jspdf` (^4.2.1) e `html2canvas-pro` (^2.2.1), carregados por `import()` dinâmico; `html2canvas-pro` é usado por suportar cores `oklch/lab` do Tailwind v4. 🟢
- `@/lib/supabase-browser` (leituras e Storage com a sessão), `@/lib/audit-actions` (rótulos). 🟢
- Tabelas: `requisitions`, `quotations`, `quotation_suppliers`, `approvals`, `purchases`, `receipts`, `audit_logs`. 🟢
- Baldes: `travel-docs` (fotos), `requisition-pdfs` (PDFs). 🟢
- Consumidores: `routes/movimentacoes.tsx` (`generateAndSaveRequisitionPdf`), `features/comando/pdf.ts` (`renderHtmlToPdfBlob`). 🟢
- Navegador: iframe, canvas, `Blob`, `URL.createObjectURL`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Geração inteiramente no navegador, sem serviço (substitui o `reportgen.io`) | `database/012:1`; `CLAUDE.md` | 🟢 |
| HTML → imagem → PDF de página única, para evitar cortes de blocos coloridos na paginação do jsPDF | `client.ts:136-138` | 🟢 |
| Iframe fora da tela com largura fixa de A4 a 96 dpi | `client.ts:114-120` | 🟢 |
| `html2canvas-pro` no lugar de `html2canvas` por causa de `oklch/lab` | `client.ts:109` | 🟢 |
| Bibliotecas pesadas por `import()` sob demanda | `client.ts:107-110` | 🟢 |
| Leitura com a sessão do usuário (RLS), não por chave de serviço | `client.ts:14-51` | 🟢 |
| Bloco dedicado por módulo escrito à mão (M1, M2, M5, M6); M3/M4/M7 genérico | `template.ts:106-433` | 🟢 |
| Rótulos de M2/M5 copiados em vez de importados | `template.ts:170-300` | 🟢 |
| Tradução de ações pelo dicionário único | `template.ts:1-13` | 🟢 |
| Um arquivo por ticket com `upsert` | `client.ts:158-161` | 🟢 |
| URLs assinadas curtas (5 min para foto, 1 h para o PDF) | `client.ts:9`, `:166` | 🟢 |
| Montagem do HTML por texto, sem biblioteca de modelos nem escape | `template.ts` | 🟢 |
| Testes de regressão por módulo (M2 e M5), depois de bugs reportados | `__tests__/template.test.ts:68-72`, `:102-103` | 🟢 |

## Estado Interno

- **Nenhum estado persistente na unit:** cada geração lê, monta e envia do zero. 🟢
- **Efeitos globais:** grava `window.html2canvas` (global) e cria/remove um iframe no `document.body`; duas gerações simultâneas criam dois iframes independentes. 🟢
- **Storage:** `<ticket>.pdf` no balde `requisition-pdfs` (um por ticket, sobrescrito). 🟢
- **Tela:** `exportLoading`, `exportResult` (tamanho, links, datas) no componente de Movimentações. 🟢

## Observabilidade

- Nenhum log, métrica ou rastreio; erros viram `Error` com mensagem e são mostrados em `toast` pela tela. 🟢
- Sem registro de quem gerou o PDF nem de quando (o Storage guarda a data do objeto). 🟡
- Sem medição do tempo de geração, do tamanho do canvas ou do arquivo. 🟢

## Riscos e Lacunas

- 🔴 HTML sem escape, escrito num iframe de mesma origem e sem `sandbox`: XSS armazenado com a sessão de quem gera.
- 🔴 Política do balde aberta a qualquer autenticado (leitura e substituição de qualquer PDF).
- 🟡 Falha no envio ao Storage **impede o download** (o `Blob` só é devolvido depois do envio); o usuário perde o PDF que já foi gerado.
- 🟡 Página única em imagem: sem texto, sem paginação, limite de canvas e de 10 MB.
- 🟡 Espera fixa de 300 ms para imagens; fotos em série.
- 🟡 Blocos por módulo e rótulos duplicados; M3/M4/M7 genéricos.
- 🟡 `BuildInput` sem tipos fortes (`Record<string, unknown>` em tudo): erros de nome de campo só aparecem em tempo de execução (já causou o bug do `fullName`).
- 🟡 `window.html2canvas` global e iframes simultâneos.
- 🔴 `comando/pdf-template.ts` e a existência de colunas como `approver_name` não conferidos.
