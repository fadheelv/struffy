import Foundation

public enum RupiahParser {
    /// Nominal pertama dalam teks, dalam rupiah. Bagian desimal (",00" atau ".00") dibuang.
    /// Mengembalikan `nil` kalau pengelompokan angkanya tidak wajar, misalnya "59," atau "1.254.00".
    /// Itu tanda ada digit yang tidak terbaca OCR, jadi nominalnya tidak boleh ditebak.
    public static func parse(_ text: String) -> Int? {
        let text = joiningSplitGroups(text)
        guard let range = text.firstMatch(#"\d[\d.,]*"#) else { return nil }
        let token = String(text[range])
        var number = token
        while let last = number.last, last == "." || last == "," { number.removeLast() }

        if number.matches(#"^\d+$"#) {
            // "59," adalah nominal yang terpotong, "59" bukan.
            return number == token ? Int(number) : nil
        }
        if number.matches(#"^\d{1,3}([.,]\d{3})+$"#) { return digits(number) }
        // Desimal: dua digit terakhir, dengan pemisah yang berbeda dari pemisah ribuan.
        if number.matches(#"^(\d+|\d{1,3}(\.\d{3})+(?=,)|\d{1,3}(,\d{3})+(?=\.))[.,]\d{2}$"#) {
            return digits(String(number.dropLast(3)))
        }
        return nil
    }

    /// Benar kalau baris hanya berisi nominal, dengan atau tanpa "Rp".
    public static func isAmountOnly(_ line: String) -> Bool {
        joiningSplitGroups(line).trimmed.matches(#"^(rp\.?)?\s*\d[\d.,]*$"#)
    }

    /// OCR kadang menyisipkan spasi setelah pemisah ribuan: "160, 001".
    private static func joiningSplitGroups(_ text: String) -> String {
        text.replacingOccurrences(of: #"(?<=\d[.,])\s+(?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
    }

    private static func digits(_ text: String) -> Int? { Int(text.filter(\.isNumber)) }
}
