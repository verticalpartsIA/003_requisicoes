# pdf

> Spec `requirements.md` da unit **PDF da requisição**: geração, no navegador, do PDF com o histórico completo de um ticket (`src/features/pdf`), salvo no Storage e baixado pelo usuário.
> Fontes lidas por inteiro: `src/features/pdf/client.ts` (183 linhas), `template.ts` (606), `__tests__/template.test.ts` (161), `database/012_requisition_pdfs_bucket.sql`. Conferidos por busca: consumidores (`routes/movimentacoes.tsx`, `features/comando/pdf.ts`), ausência de função de escape de HTML em `src`, versões de `jspdf` e `html2canvas-pro`.
> Fora do escopo (outras units): o PDF do Quadro de Comando (`quadro-comando-m7`: `comando/pdf-template.ts`, que só reutiliza `renderHtmlToPdfBlob`), a tela que chama a geração (`movimentacoes`), os dados que cada módulo grava em `module_data` (`m1`…`m6`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Um clique em "Exportar → PDF" na tela de Movimentações lê, com a sessão do usuário (RLS), a requisição e suas etapas (cotação, aprovação, compra, recebimento, trilha), monta uma página HTML, a **renderiza em uma imagem única** num iframe oculto (`html2canvas-pro`), embute a imagem num PDF (`jsPDF`) com a largura de uma A4 e altura sob medida, **grava** o arquivo no balde `requisition-pdfs` como `<ticket>.pdf` e devolve o arquivo (para download) e um link assinado de 1 hora. Não há serviço de backend. 🟢

## Responsabilidades

- Buscar todos os dados do ticket pelo número, com URLs assinadas das fotos (itens M1, carga M5, documentos dos viajantes M2). 🟢
- Montar o HTML do documento com cabeçalho, V1 (requisição), dados do módulo, V2 a V5 e histórico de ações. 🟢
- Rasterizar o HTML e produzir um PDF de página única. 🟢
- Salvar o PDF no Storage (sobrescrevendo) e devolver um link assinado. 🟢
- Expor `renderHtmlToPdfBlob` para outros documentos (o do Quadro de Comando). 🟢

## Regras de Negócio

### Dados lidos

- **RN-01** — A leitura usa `supabaseBrowser` (sessão do usuário, **sujeita à RLS**): o que o usuário não pode ver não entra no PDF. Requisição por `ticket_number` (`select *`); cotação com `quotation_suppliers(*)`; **a última** aprovação (`order created_at desc limit 1`); compra; recebimento; trilha por `ticket_number` em ordem crescente. 🟢 (`client.ts:13-51`)
- **RN-02** — Requisição inexistente: "Requisição <ticket> não encontrada."; erro de leitura: "Falha ao buscar requisição: …". **Erros das demais leituras são ignorados** (só `data`): seção ausente sem aviso. 🟢 (`:19-20`, `:22-51`)
- **RN-03** — As leituras de cotação, compra e recebimento usam `.maybeSingle()`; se houver mais de uma linha, o cliente devolve erro e `data` fica nulo (seção some). A aprovação mostra só a **mais recente**; tickets com várias aprovações (por alçada, ciclos) perdem o histórico das anteriores. 🟡 (`:26-45`)
- **RN-04** — Fornecedores ordenados com o **vencedor primeiro** (`is_winner`). 🟢 (`:53-54`)
- **RN-05** — Fotos: URLs assinadas de **5 minutos** do balde `travel-docs`, buscadas **uma a uma, em sequência**: M1 (cada item `photo_path`, ou `photo_path` do formato antigo), M5 (`cargo_photo_path`), M2 (documento de cada viajante, `docPhotoPath` ou `doc_photo_path`). Foto sem URL é omitida em silêncio. 🟢 (`:56-88`)
- **RN-06** — Os demais módulos (M3, M4, M6, M7) **não têm fotos** no PDF. 🟢 (ausência)

### Conteúdo do documento

- **RN-07** — Estrutura fixa: cabeçalho (marca, "Sistema de Requisições — Histórico Completo", número do ticket, módulo e status), **V1 Requisição**, **seção do módulo**, **V2 Cotação**, **V3 Aprovação**, **V4 Compra**, **V5 Recebimento**, **Histórico de Ações** e rodapé com "Documento confidencial" e a data de geração (fuso do navegador). Seção sem dado não aparece. 🟢 (`template.ts:569-605`)
- **RN-08** — **V1:** título; descrição (**omitida** em M1 com vários itens, porque a tabela de itens já mostra); justificativa; requisitante, e-mail, departamento, módulo (rótulo), urgência, data desejada, criado em e (concluído em **ou** status). Valores vazios viram "—". 🟢 (`:87-102`)
- **RN-09** — **Blocos dedicados por módulo, escritos à mão:** M1 (tabela de itens com código, produto, descrição com especificações/marca/modelo, quantidade, fotos; formato antigo de item único), M2 (origem, destino, datas, duração, transporte, classe, horário, bagagem, hotel, carro, objetivos, obra, justificativa de prazo curto, viajantes com documento e foto), M5 (cliente, encarregado, origem, destino, veículo, carga, recebedor, peso, dimensões, datas, restrições, autorização da prefeitura, foto, elevadores, transporte, munck, equipamentos), M6 (categorias, especificações, quantidade, dias, datas, local). **M3, M4 e M7 caem num bloco genérico** que imprime cada campo não vazio com o **nome técnico da chave** (`_` → espaço) e arrays unidos por vírgula. 🟢 (`:106-433`)
- **RN-10** — **Os blocos não acompanham sozinhos o que os formulários gravam.** Qualquer campo novo em `module_data` de M1, M2, M5 ou M6 **não aparece** no PDF até alguém editar este arquivo; o bloco M6 já não imprime tudo que o formulário pode gravar (🟡 não comparado campo a campo). Este problema já causou bugs (M2, M5). 🟢 (comentários `template.ts:167-169`; `CLAUDE.md`; testes de regressão)
- **RN-11** — **Rótulos duplicados:** as listas de rótulos de M2 e M5 (modos de transporte, objetivos, classes, veículos, carga, munck, equipamentos) são cópias das de `routes/trips.tsx` e `routes/movimentacoes.tsx`; mudar uma não muda as outras. 🟢 (`:170-300`; `movimentacoes.tsx:338-370`)
- **RN-12** — **V2:** um cartão por fornecedor (nome, "✓ Vencedor" ou "Não selecionado", preço, prazo, "Recebida/Pendente", observações), com contagem de propostas recebidas e o **critério de seleção** quando existe. Preço em `R$` com 2 casas e espaço sem quebra. 🟢 (`:443-477`)
- **RN-13** — **V3:** nível, decisão (**Aprovado**, **Rejeitado** ou **Pendente**; qualquer outro valor mostra "Pendente"), valor total, data da decisão, **aprovador** (se `approver_name` existir) e justificativa. 🟢 (`:481-505`) 🟡 a tabela `approvals` tem `approver_id`; o campo `approver_name` não foi encontrado nesta leitura
- **RN-14** — **V4:** fornecedor, valor pago, forma de pagamento, número do pedido/NF, data, observações. **V5:** condição (`ok` → "OK — Conforme", `damaged` → "Danificado", **qualquer outro → "Divergente"**), entregador, data, observações. 🟢 (`:509-544`)
- **RN-15** — **Histórico:** cada evento com rótulo traduzido (fonte única `audit-actions`; `STATUS_CHANGED` mostra "→ novo status"), ator, data e **todos os campos de `details`** como "chave: valor" (exceto `stage` e `vpclick_task_id`), inclusive objetos aninhados como `[object Object]` (pela conversão de texto). **Não filtra `VPCLICK_TASK_CREATED`** (diferente da timeline). 🟢 (`:548-567`) 🟡 formato de objetos
- **RN-16** — As datas saem em `pt-BR` no **fuso do navegador**; datas só de dia (M2) são tratadas sem fuso para não deslocar o dia. 🟢 (`:32-40`, `:201-209`)

### Renderização e arquivo

- **RN-17** — Renderização: iframe fora da tela (largura 794 px, ~A4 a 96 dpi), `document.write` do HTML, espera `load` e **mais 300 ms** para as imagens, `html2canvas-pro` com `scale: 2` e `useCORS`; a imagem JPEG (qualidade 0,92) vai numa **única página** com largura A4 (595,28 pt) e **altura proporcional** ao conteúdo. Decisão declarada: a paginação automática do jsPDF cortava blocos coloridos. 🟢 (`client.ts:102-155`)
- **RN-18** — Consequências: o PDF **não tem texto selecionável nem pesquisável** (é uma imagem); **não tem quebra de página** (um ticket longo vira uma página altíssima, que não imprime bem em A4); e há **limite de tamanho de tela (canvas)** dos navegadores: acima de certo número de pixels (em geral entre ~16 000 e ~32 000 de altura, ainda menor em celulares) a imagem pode sair **cortada ou em branco**, sem erro. Com `scale: 2`, isso ocorre por volta de 8 000 px de conteúdo. 🟡 (decorre do desenho; não há teste nem medição)
- **RN-19** — O iframe é sempre removido ao final (`finally`). 🟢 (`:152-154`)
- **RN-20** — `html2canvas` é registrado em `window.html2canvas` porque o `jsPDF.html()` o procura (não é usado diretamente aqui). As bibliotecas são carregadas sob demanda (`import()`), fora do pacote inicial. 🟢 (`:107-112`)
- **RN-21** — Armazenamento: balde privado `requisition-pdfs` (limite de **10 MB**, só `application/pdf`); nome `<ticket>.pdf` com **`upsert: true`** — **um arquivo por ticket, sobrescrito a cada geração**; link assinado de **1 hora**. Falhas: "Falha ao salvar PDF no Supabase: …" e "Falha ao gerar link do PDF: …". 🟢 (`client.ts:4`, `:157-170`; `database/012:3-10`)
- **RN-22** — A `generateAndSaveRequisitionPdf` devolve o `Blob` e o link; a tela usa o `Blob` para o download imediato e mostra o link com validade de 1 hora. **Um PDF muito grande pode passar de 10 MB** (imagem JPEG de página única com fotos) e o envio falha; o erro chega ao usuário, mas o download local já aconteceu. 🟢 (`movimentacoes.tsx:1342-1361`) 🟡 tamanho típico

### Segurança

- **RN-23** — **Nenhum valor é escapado ao montar o HTML.** Título, descrição, justificativa, nomes, observações, critério de seleção, **detalhes da trilha**, nomes de fornecedor, URLs de imagem etc. entram como texto cru dentro de `innerHTML`/`document.write`. Um valor com marcação (por exemplo, `<img src=x onerror=…>` num título digitado por qualquer solicitante) é **interpretado**. 🟢 (`template.ts` inteiro; nenhuma função de escape em `src`)
- **RN-24** — O iframe é escrito por `contentDocument.write` e herda a **mesma origem** da aplicação: um script injetado executa com acesso ao `window.parent`, ao `localStorage`/sessão e às chamadas autenticadas de **quem gera o PDF** (normalmente um `admin`, que é quem vê Movimentações). O ataque vem de **dados armazenados** por outro usuário (XSS armazenado). Não há `sandbox` no iframe. 🟢 (`client.ts:114-127`) 🟡 exploração real (depende de a política de conteúdo do site bloquear script em linha; não há CSP no repositório)
- **RN-25** — A **política de Storage** permite a **qualquer usuário autenticado** inserir, **atualizar** e **ler** qualquer arquivo do balde `requisition-pdfs`: um usuário comum pode **ler o PDF de qualquer ticket** (o nome é o número do ticket, previsível) mesmo sem poder ver a requisição pela RLS, e **substituir** o PDF de outro ticket. 🟢 (`012:12-23`)
- **RN-26** — O PDF contém dados pessoais (documentos e fotos de viajantes, e-mails) e valores; o rodapé diz "Documento confidencial", mas o arquivo **fica guardado sem prazo** e só é substituído quando o mesmo ticket é gerado de novo. 🟢 (`:157-170`) 🟡 política de retenção
- **RN-27** — O link assinado de 1 hora e as URLs de foto de 5 minutos são curtas; as fotos ficam **embutidas na imagem** do PDF, então o arquivo final não depende delas. 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Gerar PDF com o histórico completo de um ticket | Must | PDF com cabeçalho, V1, módulo, V2 a V5, histórico e rodapé |
| RF-02 | Mostrar os dados específicos de cada módulo | Must | M1, M2, M5 e M6 com bloco próprio; os demais, genérico |
| RF-03 | Embutir fotos (itens M1, carga M5, documentos M2) | Should | Imagem aparece no PDF quando existe foto |
| RF-04 | Salvar o PDF no Storage e devolver link assinado de 1 h | Must | Arquivo `<ticket>.pdf` no balde; link válido por 1 hora |
| RF-05 | Entregar o arquivo para download imediato | Must | O navegador baixa `vpreq-<ticket>-<data>.pdf` |
| RF-06 | Traduzir as ações da trilha | Must | Rótulos pelo dicionário único; ação nova cai no texto cru |
| RF-07 | Reutilizar a renderização para outros documentos | Should | `renderHtmlToPdfBlob` usado pelo PDF do Quadro de Comando |
| RF-08 | Falhar com mensagem clara | Should | Ticket inexistente, falha de gravação e de link mostram texto |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | HTML montado **sem escape**, escrito num iframe de mesma origem | `template.ts`; `client.ts:114-127` | 🟢 |
| Segurança | Qualquer autenticado lê e sobrescreve qualquer PDF do balde | `database/012:12-23` | 🟢 |
| Segurança | Leitura dos dados respeita a RLS do usuário | `client.ts:14-51` | 🟢 |
| Privacidade | PDFs com dados pessoais retidos sem prazo; URLs assinadas curtas | `client.ts:157-170` | 🟢 |
| Performance | Bibliotecas carregadas sob demanda; fotos buscadas em série; rasterização a 2× | `client.ts:107`, `:63-87`, `:144` | 🟢 |
| Performance | Página única: altura sem limite, risco de canvas grande e de arquivo grande | `client.ts:136-149` | 🟡 |
| Disponibilidade | Roda no navegador do usuário; sem serviço externo | `CLAUDE.md`; `client.ts` | 🟢 |
| Acessibilidade | PDF em imagem: sem texto selecionável nem leitura por leitor de tela | `client.ts:148-149` | 🟢 |
| Integridade | Um arquivo por ticket, sobrescrito; sem versão nem data no nome | `client.ts:158-161` | 🟢 |
| Manutenibilidade | Blocos por módulo escritos à mão e rótulos duplicados | `template.ts:106-433` | 🟢 |
| Testabilidade | `buildHtml` é função pura com 4 testes (M2 e M5); sem teste de M1, M6, genérico, V2–V5, histórico ou escape; renderização e Storage sem teste | `__tests__/template.test.ts` | 🟢 |

> Inferido a partir do código. Validar com a operação e com a segurança.

## Critérios de Aceitação

```gherkin
Dado um ticket M2 com viajantes e dados de viagem
Quando o PDF é gerado
Então aparecem origem, destino, datas, transporte, hospedagem, objetivo, obra e os viajantes com nome e documento

Dado um ticket M1 com 20 itens e fotos
Quando o PDF é gerado
Então há uma tabela com 20 linhas e uma foto por item que tenha foto, e a descrição corrida não se repete em V1

Dado um ticket com cotação de 3 fornecedores, um vencedor
Quando o PDF é gerado
Então o vencedor aparece primeiro, com "✓ Vencedor", e o critério de seleção é exibido

Dado um ticket sem aprovação, compra nem recebimento
Quando o PDF é gerado
Então as seções V3, V4 e V5 não aparecem

Dado um número de ticket que não existe
Quando o PDF é gerado
Então aparece "Requisição <ticket> não encontrada." e nenhum arquivo é gravado

Dado o mesmo ticket gerado duas vezes
Quando a segunda geração termina
Então o arquivo `<ticket>.pdf` do balde é substituído e o link novo vale 1 hora

Dado um título de requisição contendo marcação HTML
Quando o PDF é gerado
Então hoje a marcação é interpretada no iframe   # comportamento atual, ver lacuna 1
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Geração do PDF com histórico completo | Must | Prestação de contas do ticket |
| Dados específicos por módulo | Must | Sem eles o PDF não representa o pedido |
| Armazenamento e link assinado | Must | Fecha o fluxo de exportação |
| Fotos embutidas | Should | Documenta carga, itens e viajantes |
| Reutilização para o Quadro de Comando | Should | Evita um segundo gerador |
| Tradução de ações | Must | Compreensão do histórico |

> Prioridade inferida pelo uso em Movimentações e pelo histórico de bugs registrados.

## Lacunas e Riscos

1. 🔴 **Sem escape de HTML** em `buildHtml`, com escrita num iframe de mesma origem e sem `sandbox`: XSS armazenado, executado com a sessão de quem gera o PDF.
2. 🔴 **Política de Storage aberta**: qualquer autenticado lê e substitui qualquer PDF; o nome do arquivo é o número do ticket.
3. 🟡 **PDF em imagem de página única**: sem texto pesquisável, sem paginação, risco de imagem cortada ou em branco em tickets longos e de arquivo acima de 10 MB.
4. 🟡 **Blocos por módulo não acompanham os formulários**; M3, M4 e M7 imprimem chaves técnicas; rótulos duplicados em três arquivos.
5. 🟡 **Só a aprovação mais recente** e `.maybeSingle()` em outras tabelas: histórico incompleto quando há várias linhas.
6. 🟡 **Erros das leituras secundárias engolidos**: seções somem sem aviso.
7. 🟡 **Detalhes da trilha** impressos sem filtro (objetos viram `[object Object]`; pode expor dado interno); `VPCLICK_TASK_CREATED` aparece.
8. 🟡 **Retenção sem prazo** de PDFs com dados pessoais; nome de arquivo sem data ou versão.
9. 🟡 **Fotos buscadas em série** (lento com muitos itens); falha de foto silenciosa.
10. 🟡 **Teste só de M2 e M5**; dados do teste usam status que não existe no sistema (`COMPLETED`).
11. 🔴 **`approver_name`**: campo usado na seção V3 não encontrado no esquema lido; pode nunca aparecer.
12. 🔴 **Cobertura:** `comando/pdf-template.ts` (PDF do M7) não lido aqui; a `approvals` pode ter colunas não conferidas; limite real do canvas não medido.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/pdf/client.ts` | `fetchRequisitionPdfData`, `signedImageUrl`, `renderHtmlToPdfBlob`, `uploadRequisitionPdf`, `generateAndSaveRequisitionPdf`, `GeneratedPdf` | 🟢 |
| `src/features/pdf/template.ts` | `buildHtml`, `BuildInput`, `actionLabel` (local), ajudantes de HTML (`fld`, `card`, `pill`, `imgBox`, `sectionHead`) | 🟢 |
| `src/features/pdf/__tests__/template.test.ts` | M2 e M5 (4 casos) | 🟢 |
| `database/012_requisition_pdfs_bucket.sql` | balde e políticas | 🟢 |
| `src/lib/audit-actions.ts` | `actionLabel` (fonte única, ver `auditoria-e-logs`) | 🟢 |
| `src/features/comando/pdf.ts`, `pdf-template.ts` | consumidores (`renderHtmlToPdfBlob`) | 🟡 só a importação |
