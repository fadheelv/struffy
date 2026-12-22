import Foundation

public enum RupiahParser {
    /// Nominal pertama dalam teks, dalam rupiah. Bagian desimal (",00" atau ".00") dibuang.
    public static func parse(_ text: String) -> Int? {
        guard let range = text.firstMatch(#"\d[\d.,]*\d|\d"#) else { return nil }
        var token = String(text[range])
        if let decimals = token.firstMatch(#"[.,]\d{2}$"#) {
            token.removeSubrange(decimals)
        }
        return Int(token.filter { $0 != "." && $0 != "," })
    }

    /// Benar kalau baris hanya berisi nominal, dengan atau tanpa "Rp".
    public static func isAmountOnly(_ line: String) -> Bool {
        line.trimmed.matches(#"^(rp\.?)?\s*\d[\d.,]*$"#)
    }
}
