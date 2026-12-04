/** Espera as imagens do documento terminarem de carregar (ou falharem), com teto.
 *
 *  Antes o PDF sempre esperava 300 ms fixos "para as imagens carregarem" — mesmo
 *  sem nenhuma imagem (metade do tempo total de um PDF de texto). Agora:
 *  - sem `<img>` pendente: retorna na hora;
 *  - com imagens (URLs assinadas): espera o `load`/`error` de cada uma, no máximo
 *    `timeoutMs` (uma imagem lenta não trava a geração para sempre). */
export function waitForImages(doc: Document, timeoutMs = 3000): Promise<void> {
  const pending = Array.from(doc.images).filter((img) => !img.complete);
  if (pending.length === 0) return Promise.resolve();

  return new Promise<void>((resolve) => {
    let left = pending.length;
    const timer = setTimeout(resolve, timeoutMs);
    const done = () => {
      if (--left === 0) {
        clearTimeout(timer);
        resolve();
      }
    };
    pending.forEach((img) => {
      img.addEventListener("load", done, { once: true });
      img.addEventListener("error", done, { once: true });
    });
  });
}
