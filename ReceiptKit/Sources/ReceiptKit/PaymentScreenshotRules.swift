import Foundation

enum PaymentScreenshotRules {
    private static let sources: [(pattern: String, source: PaymentSource)] = [
        (#"\bgopay\b"#, .gopay),
        (#"\bshopeepay\b"#, .shopeepay),
        (#"\bovo\b"#, .ovo),
        (#"\bdana\b"#, .dana),
        (#"\b(bca|mandiri|livin|bri|brimo|bni|jenius|seabank|blu)\b"#, .bank),
    ]

    static func source(of lines: [String]) -> PaymentSource? {
        // "Sumber dana" dan sejenisnya muncul di bukti transfer bank, bukan berarti aplikasi DANA.
        let text = lines.joined(separator: "\n").replacingOccurrences(
            of: #"\b(sumber[ \t]+dana|dana[ \t]+(masuk|keluar))\b"#, with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        return sources.first { text.matches($0.pattern) }?.source
    }

    static func isIncoming(_ lines: [String]) -> Bool {
        lines.contains {
            $0.matches(#"\b(top[\s-]?up|isi saldo|dana masuk|uang masuk|transfer masuk|terima uang|diterima dari|rekening sendiri|pindah saldo)\b"#)
        }
    }

    static func fields(
        from lines: [String], source: PaymentSource
    ) -> (fields: ReceiptFields, totalCandidates: [Int]) {
        let adminFee = lines.indices.lazy.compactMap {
            PaperReceiptRules.value(after: #"\b(biaya admin|biaya layanan|admin fee)\b"#, at: $0, in: lines)
        }.first

        // Label "total" juga mencakup "total bayar" dan "total pembayaran".
        // Total bayar sudah termasuk diskon dan biaya admin. Biaya admin dicatat terpisah, jadi dikurangkan.
        let paid = PaperReceiptRules.values(after: PaperReceiptRules.totalLabel, in: lines)
        let candidates = paid.isEmpty
            ? PaperReceiptRules.values(after: #"\b(nominal|jumlah)\b"#, in: lines)
            : paid.map { $0 - (adminFee ?? 0) }.filter { $0 > 0 }

        let fields = ReceiptFields(
            merchant: MerchantName.tidy(merchant(in: lines)),
            date: PaperReceiptRules.date(in: lines),
            total: candidates.count == 1 ? candidates[0] : nil,
            adminFee: adminFee,
            source: source
        )
        return (fields, candidates)
    }

    private static func merchant(in lines: [String]) -> String {
        for (index, line) in lines.enumerated() {
            // "Merchant ID" dan "Merchant PAN" di bukti QRIS berisi nomor, bukan nama.
            guard let label = line.firstMatch(#"^\s*(nama merchant|merchant(?!\s+(id|pan)\b)|penerima|tujuan|ke)\b\s*:?"#)
            else { continue }
            let sameLine = String(line[label.upperBound...]).trimmed
            if !sameLine.isEmpty { return sameLine }
            if lines.indices.contains(index + 1), !lines[index + 1].trimmed.isEmpty {
                return lines[index + 1].trimmed
            }
        }
        return PaperReceiptRules.unnamedMerchant
    }
}
