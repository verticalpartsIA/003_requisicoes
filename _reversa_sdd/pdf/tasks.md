# pdf, Tarefas de Implementação

> Sequência executável para reimplementar a unit PDF da requisição (`src/features/pdf`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Pacotes `jspdf` e `html2canvas-pro` instalados (carregados sob demanda). 🟢
- [ ] Tabelas `requisitions`, `quotations`, `quotation_suppliers`, `approvals`, `purchases`, `receipts`, `audit_logs`, com RLS de leitura para o usuário. 🟢
- [ ] Balde privado `requisition-pdfs` (10 MB, `application/pdf`) e balde `travel-docs` (fotos). 🟢
- [ ] `lib/audit-actions` (`actionLabel`) e `lib/supabase-browser`. 🟢
- [ ] Tela de Movimentações com o diálogo de exportação (unit `movimentacoes`). 🟢

## Tarefas

### Banco e Storage

- [ ] T-01, Criar o balde `requisition-pdfs` (privado, 10 MB, só `application/pdf`) e as políticas de inserção, atualização e leitura.
  - Origem no legado: `database/012_requisition_pdfs_bucket.sql`
  - Critério de pronto: balde existe; upload de PDF funciona; outro tipo é recusado. **Políticas devem ser as corrigidas por T-24.**
  - Confiança: 🟢

### Leitura de dados

- [ ] T-02, `fetchRequisitionPdfData`: ler a requisição por `ticket_number`; em paralelo, cotação (com fornecedores), última aprovação, compra, recebimento e trilha crescente; ordenar fornecedores com o vencedor primeiro; erros claros para inexistente e falha de leitura.
  - Origem: `src/features/pdf/client.ts:13-54`
  - Critério de pronto: ticket inexistente falha com "Requisição <ticket> não encontrada."; vencedor aparece primeiro.
  - Confiança: 🟢

- [ ] T-03, URLs assinadas de foto (5 min, balde `travel-docs`) para M1 (item ou formato antigo), M5 (carga) e M2 (documento de cada viajante, `docPhotoPath` ou `doc_photo_path`); mapa `imageUrls` (`item_<i>`, `photo`, `cargo`, `traveler_<i>`).
  - Origem: `client.ts:7-11`, `:56-88`
  - Critério de pronto: foto sem URL é omitida; chaves do mapa batem com as usadas no gerador.
  - Confiança: 🟢

### Gerador de HTML

- [ ] T-04, Esqueleto do documento: cabeçalho (marca, ticket, módulo, status), rodapé com data, ajudantes (`fld`, `grid2`, `card`, `pill`, `sectionHead`, `imgBox`), formatadores (`f`, `fP` em reais com espaço sem quebra, `fDate` em `pt-BR`) e `BuildInput`.
  - Origem: `src/features/pdf/template.ts:17-78`, `:569-605`
  - Critério de pronto: valor vazio vira "—"; preço com 2 casas.
  - Confiança: 🟢

- [ ] T-05, Seção V1 (título, descrição omitida em M1 multi-item, justificativa, requisitante, e-mail, departamento, módulo, urgência, data desejada, criado em, concluído em ou status).
  - Origem: `template.ts:80-102`
  - Critério de pronto: M1 com itens não repete a descrição corrida.
  - Confiança: 🟢

- [ ] T-06, Bloco do módulo M1: tabela de itens (número, código, produto, descrição com especificação/marca/modelo, quantidade), local de entrega, fotos por item; formato antigo de item único.
  - Origem: `template.ts:107-165`
  - Critério de pronto: 20 itens geram 20 linhas; foto aparece onde há URL.
  - Confiança: 🟢

- [ ] T-07, Bloco M2: origem, destino, datas sem fuso, duração, transporte, dados de voo (classe, horário, bagagem), hotel e carro, objetivos, número da obra, justificativa de prazo curto, viajantes (nome, tipo e número do documento, foto), com rótulos.
  - Origem: `template.ts:166-268`; teste M2
  - Critério de pronto: teste M2 do legado passa; `full_name`/`doc_type` em snake_case.
  - Confiança: 🟢

- [ ] T-08, Bloco M5: cliente, encarregado, origem, destino, veículo, carga, recebedor, peso, medidas, datas, restrições, autorização da prefeitura, foto, elevadores, transporte, munck, equipamentos adicionais, com rótulos.
  - Origem: `template.ts:269-412`; teste M5
  - Critério de pronto: teste M5 do legado passa ("Paleteira × 2", "20 a 25 toneladas").
  - Confiança: 🟢

- [ ] T-09, Bloco M6 (categorias, especificações, quantidade, dias, datas, local) e **bloco genérico** (cada campo não vazio com o nome da chave; arrays unidos).
  - Origem: `template.ts:413-433`
  - Critério de pronto: M3 e M4 imprimem os campos preenchidos; fotos não entram no genérico.
  - Confiança: 🟢

- [ ] T-10, Seções V2 (cartão por fornecedor, selo "Vencedor", proposta recebida, observações, critério de seleção), V3 (nível, decisão, valor, data, aprovador, justificativa), V4 (compra) e V5 (recebimento, com condição).
  - Origem: `template.ts:443-544`
  - Critério de pronto: seção sem dado não aparece; decisão e condição com as cores e textos do legado.
  - Confiança: 🟢

- [ ] T-11, Histórico de ações: rótulo traduzido (com "→ novo status" em `STATUS_CHANGED`), ator, data e campos de `details` (exceto `stage` e `vpclick_task_id`).
  - Origem: `template.ts:8-13`, `:548-567`
  - Critério de pronto: ação desconhecida mostra o texto cru; contagem no título.
  - Confiança: 🟢

### Rasterização, arquivo e uso

- [ ] T-12, `renderHtmlToPdfBlob`: importar as bibliotecas sob demanda, registrar `window.html2canvas`, criar o iframe fora da tela (794 px), escrever o HTML, esperar `load` e 300 ms, rasterizar (`scale: 2`, `useCORS`), criar PDF de página única com largura A4 e altura proporcional, JPEG 0,92; remover o iframe no `finally`.
  - Origem: `client.ts:102-155`
  - Critério de pronto: devolve `Blob` PDF; o iframe some mesmo com erro.
  - Confiança: 🟢

- [ ] T-13, `uploadRequisitionPdf` (`<ticket>.pdf`, `upsert`, tipo PDF) e link assinado de 1 h; erros "Falha ao salvar PDF no Supabase" e "Falha ao gerar link do PDF".
  - Origem: `client.ts:157-170`
  - Critério de pronto: segunda geração sobrescreve; link válido por 1 hora.
  - Confiança: 🟢

- [ ] T-14, `generateAndSaveRequisitionPdf` (lê, monta, rasteriza, grava, devolve `{blob, signedUrl}`) e uso em Movimentações (download por âncora, nome `vpreq-<ticket>-<data>.pdf`, resultado com tamanho e validade).
  - Origem: `client.ts:172-183`; `movimentacoes.tsx:1336-1361`
  - Critério de pronto: clique em Exportar → PDF baixa o arquivo e mostra o link.
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01, `buildHtml` M2 e M5 (os 4 casos existentes). 🟢
- [ ] TT-02, `buildHtml` M1 (multi-item, item único, foto), M6, genérico (M3/M4), V2 a V5 e histórico (com `STATUS_CHANGED`). 🟡 (não existe no legado)
- [ ] TT-03, **Escape de HTML:** título, justificativa, observação, critério de seleção e `details` com marcação saem como texto. 🟡
- [ ] TT-04, `fetchRequisitionPdfData` com cliente simulado: inexistente, erro de leitura, vencedor primeiro, fotos. 🟡
- [ ] TT-05, `renderHtmlToPdfBlob`: iframe removido em sucesso e em erro (com bibliotecas simuladas). 🟡
- [ ] TT-06, `uploadRequisitionPdf`: erro de envio e de link. 🟡
- [ ] TT-07, Paridade de rótulos: os mapas de M2 e M5 do PDF e da tela coincidem com os dos formulários. 🟡
- [ ] TT-08, Ticket longo (20 itens, 10 fornecedores, 100 eventos): tamanho do canvas e do arquivo dentro do limite. 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-15 **(correção, prioritária)**, **Escapar todo valor** inserido no HTML (`&`, `<`, `>`, `"`, `'`), incluindo URLs de imagem e chaves/valores de `details`; criar função única `esc()` e usá-la em `f`, `fld`, `card` e nos textos soltos (`winCriteria`, rótulos, `rl.join`).
  - Origem: RN-23; `template.ts` inteiro
  - Critério de pronto: TT-03 passa; nenhuma interpolação crua restante (busca no arquivo).
  - Confiança: 🟢

- [ ] T-16 **(correção, prioritária)**, Isolar a renderização: iframe com `sandbox` (sem `allow-scripts`; `allow-same-origin` só se o `html2canvas` precisar) ou renderizar sem `document.write` de conteúdo não escapado; avaliar CSP para o site.
  - Origem: RN-24; `client.ts:114-127`
  - Critério de pronto: um `<script>` injetado no HTML não executa na origem da aplicação.
  - Confiança: 🟡 · cuidado: sem `allow-same-origin` o `html2canvas` não consegue ler o `body` do iframe; pode exigir outra abordagem (renderizar um elemento no documento principal já escapado).

- [ ] T-17 **(correção, prioritária)**, **Restringir a política do balde** `requisition-pdfs`: leitura só de quem pode ver a requisição (admin ou `can_view_requisition`), escrita só de quem gera (e não de substituir PDF de ticket que não vê); trocar o nome para `<id da requisição>/<ticket>-<data>.pdf` (não adivinhável) ou usar caminho por requisição.
  - Origem: RN-25; `database/012:12-23`
  - Critério de pronto: usuário comum não lê nem substitui o PDF de ticket que não vê.
  - Confiança: 🟡 · decisão: nome do arquivo e quem pode gerar (hoje só `admin` vê Movimentações).

- [ ] T-18 **(correção)**, **Entregar o download mesmo se o envio ao Storage falhar**: devolver o `Blob` antes (ou junto, com `signedUrl` opcional), e mostrar aviso "PDF gerado, mas não foi salvo".
  - Origem: `client.ts:177-183`; RN-22
  - Critério de pronto: falha de envio ainda baixa o arquivo e avisa.
  - Confiança: 🟢

- [ ] T-19 **(melhoria)**, **PDF com páginas e texto**: gerar com paginação real (cortes entre cartões, sem partir blocos) e, se possível, texto vetorial (`jsPDF` com fontes ou `pdfmake`/impressão do navegador); alternativa mínima: dividir a imagem em páginas A4 em pontos de corte seguros.
  - Origem: RN-17, RN-18; `client.ts:136-149`
  - Critério de pronto: ticket longo gera várias páginas A4 legíveis; texto pesquisável (na opção vetorial).
  - Confiança: 🔴 · decisão de produto e técnica (a imagem única foi escolhida para evitar cortes).

- [ ] T-20 **(correção)**, Tratar limites: medir altura do canvas e, acima do limite seguro, reduzir a escala ou dividir em páginas; avisar quando o PDF passar de ~8 MB (limite de 10 MB do balde).
  - Origem: RN-18, RN-22
  - Critério de pronto: TT-08 passa; nenhum PDF sai em branco silenciosamente.
  - Confiança: 🟡

- [ ] T-21 **(correção)**, Ler todas as aprovações, cotações, compras e recebimentos da requisição (sem `.maybeSingle()`), mostrar o histórico de aprovações por nível e **ler os erros** das leituras secundárias (avisar "seção não carregada").
  - Origem: RN-02, RN-03; `client.ts:22-51`
  - Critério de pronto: ticket com 2 aprovações mostra as 2; falha de leitura aparece no documento.
  - Confiança: 🟡 · decisão: quais linhas mostrar (ver `aprovacao`).

- [ ] T-22 **(correção)**, Esperar as imagens de verdade (carregar e `decode()` de cada `<img>`, com tempo limite) em vez de 300 ms fixos; buscar as URLs assinadas em paralelo; avisar quando uma foto não carrega.
  - Origem: RN-05; `client.ts:63-87`, `:133-134`
  - Critério de pronto: nenhuma foto sai quebrada por demora; geração com 20 fotos é mais rápida.
  - Confiança: 🟢

- [ ] T-23 **(melhoria)**, **Tipar `BuildInput`** (tipos de `requisitions`, `approvals` etc.) e **unificar rótulos e campos por módulo** num único lugar compartilhado com os formulários e a tela de Movimentações, com teste de paridade; bloco genérico melhorado para M3, M4 e M7 (rótulos legíveis).
  - Origem: RN-10, RN-11; `template.ts:170-300`; `movimentacoes.tsx:338-370`
  - Critério de pronto: campo novo no formulário aparece no PDF sem editar o gerador, ou o teste de paridade falha.
  - Confiança: 🟡

- [ ] T-24 **(melhoria)**, Nome do arquivo com data/versão (histórico dos PDFs) e política de retenção (apagar após N dias); registrar na trilha quem gerou e quando.
  - Origem: RN-26; `client.ts:158`
  - Critério de pronto: PDFs antigos são mantidos ou apagados por regra; geração fica registrada.
  - Confiança: 🔴 · decisão de negócio e de privacidade.

- [ ] T-25 **(melhoria)**, Histórico: filtrar `VPCLICK_TASK_CREATED` como a timeline, formatar objetos em `details` (JSON legível) e esconder campos internos.
  - Origem: RN-15; `template.ts:548-567`
  - Critério de pronto: sem `[object Object]`; mesma lista de eventos da tela.
  - Confiança: 🟡

- [ ] T-26 **(melhoria)**, Corrigir o teste de dados (`status` real, como `CONCLUÍDO`) e conferir `approver_name` (usar `approver_id` + nome do perfil se o campo não existir).
  - Origem: RN-13; `__tests__/template.test.ts:9`; `template.ts:500`
  - Critério de pronto: aprovador aparece no PDF quando existe.
  - Confiança: 🔴 · depende do esquema real de `approvals`.

## Ordem sugerida

1. T-01, depois leitura T-02 e T-03.
2. Gerador T-04 a T-11 (T-04 primeiro; os blocos de módulo são independentes entre si).
3. T-12 a T-14 (rasterização, envio, uso).
4. Testes TT-01 e TT-02 junto do gerador; TT-04 a TT-06 junto do cliente.
5. Correções: **T-15, T-16 e T-17 primeiro** (segurança); T-15 antes de T-16. T-18 logo em seguida (simples). T-20 e T-21 depois; T-22.
6. Melhorias T-19, T-23 a T-26 por último; T-19 só depois de decidir o formato final.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Como isolar a renderização sem quebrar o `html2canvas` | T-16 | Arquitetura / segurança |
| Nome do arquivo e quem lê e gera PDFs | T-17, T-24 | Segurança / negócio |
| Formato final (imagem de página única, imagem paginada ou texto vetorial) | T-19, T-20 | Produto |
| Quais linhas de aprovação, cotação e compra mostrar | T-21 | Negócio |
| Retenção e registro de geração | T-24 | Negócio / privacidade |
| Esquema real de `approvals` (campo do aprovador) | T-26 | Quem opera o banco |

## Lacunas Pendentes (🔴)

- `comando/pdf-template.ts` (PDF do M7) usa a mesma renderização e **também precisa de escape** (T-15/T-16); não foi lido aqui (unit `quadro-comando-m7`).
- Esquema real de `approvals` (existência de `approver_name`). Bloqueia T-26.
- Limite real de canvas e tamanho típico do arquivo (nunca medidos). Bloqueiam a prioridade de T-20.
- Existência de CSP no site (não há no repositório). Afeta o risco real de T-15/T-16.
- Campos de `module_data` de M3, M4 e M6 que os formulários gravam e o PDF não imprime (não comparados). Bloqueia T-23.
