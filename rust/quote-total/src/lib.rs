//! Total da linha de cotação em centavos inteiros (sem ponto flutuante).
//!
//! unitário (centavos) × quantidade (milésimos) → total (centavos), arredondado
//! para o centavo mais próximo, metades afastando do zero. Usa i128 no produto,
//! então não estoura. Exposto via WASM para `src/lib/quote-total.ts`.

pub fn line_total_cents(unit_cents: i64, qty_milli: i64) -> i64 {
    let p = (unit_cents as i128) * (qty_milli as i128);
    let half = if p >= 0 { 500 } else { -500 };
    ((p + half) / 1000) as i64
}

#[no_mangle]
pub extern "C" fn line_total(unit_cents: i64, qty_milli: i64) -> i64 {
    line_total_cents(unit_cents, qty_milli)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn m1_000340() {
        assert_eq!(line_total_cents(3499, 10_000), 34_990);
    }
    #[test]
    fn sem_ruido_de_ponto_flutuante() {
        assert_eq!(line_total_cents(10, 3_000), 30); // 0,10 × 3
        assert_eq!(line_total_cents(1999, 3_000), 5_997);
    }
    #[test]
    fn quantidade_fracionada_arredonda_ao_centavo() {
        assert_eq!(line_total_cents(5732, 72_550), 415_857); // 57,32 × 72,55
        assert_eq!(line_total_cents(1, 500), 1); // 0,5 centavo → 1 (metade para cima)
    }
    #[test]
    fn zero_e_negativo() {
        assert_eq!(line_total_cents(0, 10_000), 0);
        assert_eq!(line_total_cents(-1, 500), -1);
    }
    #[test]
    fn nao_estoura() {
        assert_eq!(line_total_cents(i64::MAX / 1000, 1_000), i64::MAX / 1000);
    }
}
