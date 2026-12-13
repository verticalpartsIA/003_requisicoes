/** Números de WhatsApp só com dígitos, sem vazios e sem repetição (mantém a
 *  ordem). O mesmo aparelho pode aparecer duas vezes num aviso — ex.: Talita e
 *  Andreia como compradoras usam o mesmo celular — e a mensagem deve sair uma
 *  vez só. */
export function uniqueNumbers(numbers: (string | null | undefined)[]): string[] {
  const seen = new Set<string>();
  const out: string[] = [];
  for (const n of numbers) {
    const digits = (n ?? "").replace(/\D/g, "");
    if (!digits || seen.has(digits)) continue;
    seen.add(digits);
    out.push(digits);
  }
  return out;
}
