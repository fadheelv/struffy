import Foundation

enum PaperReceiptRules {
    static let unnamedMerchant = "Tanpa nama"
    /// Menerima salah baca OCR yang umum: "Tota l", "T0TAL", "TOTALÙ".
    static let totalLabel = #"\b(grand\s*)?t[o0]ta\s?l(?![a-z])"#
    /// Baris berlabel "total" yang bukan total belanja.
    static let notTotal = #"sub[\s-]*t[o0]ta|tunai|cash|kembali|change|item|qty|hemat|diskon|disc|ppn|pajak|tax|poin|point|food|beverage|makanan|minuman"#
    /// Total di bawah ini hampir pasti nominal yang terpotong atau jumlah barang.
    static let smallestTotal = 500
    /// Baris kepala struk yang bukan nama toko.
    private static let notMerchant = #"^\W*(bon|no|nota|kasir|cashier|npwp|jl|j1|jalan|tgl|tanggal|date|receipt|struk|telp|tlp|hp|wa)\b"#

    static func fields(from lines: [String]) -> (fields: ReceiptFields, totalCandidates: [Int]) {
        var candidates = values(after: totalLabel, in: lines)
        if candidates.count == 1, let larger = largestAmount(belowTotal: candidates[0], in: lines) {
            candidates.append(larger)
        }
        let fields = ReceiptFields(
            merchant: MerchantName.tidy(merchant(in: lines)),
            date: date(in: lines),
            total: candidates.count == 1 ? candidates[0] : nil,
            adminFee: nil,
            source: .paperReceipt
        )
        return (fields, candidates)
    }

    /// Struk isi saldo dompet digital: uangnya pindah tempat, bukan keluar.
    /// Hanya judul di atas total yang dihitung. Baris barang (berisi nominal) dan iklan di kaki struk
    /// tidak, supaya belanjaan tidak ikut ditolak. Top-up pulsa tetap pengeluaran.
    static func isWalletTopUp(_ lines: [String]) -> Bool {
        lines.prefix { !$0.matches(totalLabel) }.contains {
            $0.matches(#"\b(top[\s-]?up|isi saldo)\b.*\b(dana|gopay|ovo|shopeepay|linkaja|e-?money|flazz|brizzi|tapcash)\b"#)
                && !$0.matches(#"\d[.,]\s?\d{3}(?!\d)"#)
        }
    }

    static func date(in lines: [String]) -> DateComponents? {
        lines.lazy.compactMap(ReceiptDateParser.parse).first
    }

    /// Nilai unik dari semua baris berlabel, urut naik. Baris di daftar `notTotal` dilewati.
    static func values(after label: String, in lines: [String]) -> [Int] {
        let found = lines.indices.compactMap { index in
            isExcluded(lines[index]) ? nil : value(after: label, at: index, in: lines)
        }
        return Set(found.filter { $0 >= smallestTotal }).sorted()
    }

    /// "12 items Grand Total" tetap baris total, tapi "Total Item 12" bukan.
    private static func isExcluded(_ line: String) -> Bool {
        line.replacingOccurrences(of: #"\b\d+\s*items?\b"#, with: "", options: [.regularExpression, .caseInsensitive])
            .matches(notTotal)
    }

    /// Nominal di bawah baris total yang lebih besar dari totalnya, selain uang tunai dan kembalian.
    /// Itu tanda yang terbaca sebenarnya subtotal, jadi pengguna perlu mengecek.
    private static func largestAmount(belowTotal total: Int, in lines: [String]) -> Int? {
        guard let last = lines.lastIndex(where: { $0.matches(totalLabel) && !isExcluded($0) }) else { return nil }
        return lines[(last + 1)...]
            .filter { !$0.matches(notTotal) }
            .compactMap { line in
                line.firstMatch(#"(?<![\d.,])\d{1,3}([.,]\s?\d{3})+(?![\d.,]*\d)"#).flatMap { RupiahParser.parse(String(line[$0])) }
            }
            .filter { $0 > total }
            .max()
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

    /// Hanya dari kepala struk, yaitu sebelum baris pertama yang berisi nominal ribuan atau berlabel total.
    /// Tanpa batas ini, struk yang kepalanya terpotong bisa mendapat nama toko dari daftar barang.
    private static func merchant(in lines: [String]) -> String {
        let header = lines.prefix { !$0.matches(totalLabel) && !$0.matches(#"(?<![\d.,])\d{1,3}[.,]\s?\d{3}(?!\d)"#) || $0.matches(notMerchant) }
        let line = header.first {
            $0.matches(#"\p{L}.*\p{L}"#) && !$0.matches(notMerchant) && ReceiptDateParser.parse($0) == nil
        }
        let stray = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "()")).inverted
        return line?.trimmingCharacters(in: stray) ?? unnamedMerchant
    }
}
