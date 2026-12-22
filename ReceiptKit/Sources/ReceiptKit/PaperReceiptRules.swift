import Foundation

enum PaperReceiptRules {
    static let unnamedMerchant = "Tanpa nama"
    static let totalLabel = #"\b(grand\s*total|total)\b"#
    /// Baris berlabel "total" yang bukan total belanja.
    static let notTotal = #"sub\s*total|tunai|cash|kembali|change|item|qty|hemat|diskon|ppn|pajak|tax|poin|point"#

    static func fields(from lines: [String]) -> (fields: ReceiptFields, totalCandidates: [Int]) {
        let candidates = values(after: totalLabel, in: lines)
        let fields = ReceiptFields(
            merchant: merchant(in: lines),
            date: date(in: lines),
            total: candidates.count == 1 ? candidates[0] : nil,
            adminFee: nil,
            source: .paperReceipt
        )
        return (fields, candidates)
    }

    static func date(in lines: [String]) -> DateComponents? {
        lines.lazy.compactMap(ReceiptDateParser.parse).first
    }

    /// Nilai unik dari semua baris berlabel, urut naik. Baris di daftar `notTotal` dilewati.
    static func values(after label: String, in lines: [String]) -> [Int] {
        let found = lines.indices.compactMap { index in
            lines[index].matches(notTotal) ? nil : value(after: label, at: index, in: lines)
        }
        return Set(found).sorted()
    }

    /// Nominal setelah label di baris yang sama, atau di baris berikutnya kalau baris itu hanya berisi nominal.
    static func value(after label: String, at index: Int, in lines: [String]) -> Int? {
        guard let range = lines[index].firstMatch(label) else { return nil }
        if let amount = RupiahParser.parse(String(lines[index][range.upperBound...])) { return amount }
        guard lines.indices.contains(index + 1) else { return nil }
        let next = lines[index + 1]
        // "22.12.2026" juga hanya berisi angka dan titik, tapi bukan nominal.
        guard RupiahParser.isAmountOnly(next), ReceiptDateParser.parse(next) == nil else { return nil }
        return RupiahParser.parse(next)
    }

    private static func merchant(in lines: [String]) -> String {
        let line = lines.first {
            $0.matches(#"\p{L}.*\p{L}"#) && !$0.matches(totalLabel) && ReceiptDateParser.parse($0) == nil
        }
        return line?.trimmed ?? unnamedMerchant
    }
}
