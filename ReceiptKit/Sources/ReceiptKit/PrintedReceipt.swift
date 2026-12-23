import Foundation

/// Isi struk kertas yang disusun ulang dari teks OCR: barang, pajak, dan potongan.
/// Hanya ada kalau jumlah semua harganya sama dengan total yang dicatat, supaya harga yang salah baca atau
/// barang yang terlewat tidak tampil seolah benar. Ejaan nama barang tidak bisa dicek dengan cara ini.
public struct PrintedReceipt: Equatable {
    public struct Row: Equatable {
        public var name: String
        public var quantity: Int?
        /// Rupiah. Negatif untuk potongan.
        public var amount: Int

        public init(name: String, quantity: Int? = nil, amount: Int) {
            self.name = name
            self.quantity = quantity
            self.amount = amount
        }
    }

    public private(set) var items: [Row] = []
    public private(set) var extras: [Row] = []

    /// Selisih yang wajar karena struk membulatkan angka desimal.
    private static let tolerance = 2
    /// Pembulatan selalu lebih kecil dari koin Rp100.
    private static let smallestCoin = 100
    private static let subtotal = #"\bsub[\s-]*total|\btotal\s+(item|food|beverage|makanan|minuman)|^\W*items?\b|before rounding"#
    private static let extra = #"\b(pb\s?1|pb10|ppn|pajak|tax|service|charge|rounding|pembulatan|disc|discount|diskon)\b"#
    private static let ignored = #"\b(npwp|telp|tlp|hp|kasir|cashier|qris|debit|kredit|card|tunai|cash|gopay|go pay|ovo|dana|no|nota|bill|order|receipt|date|tgl|tanggal)\b"#

    /// "ITEM # 8991234567890", termasuk salah baca "TEM #" dan "!TEM #".
    private static let itemCode = #"\S?TEM\s*#\s*\d+[^\s.,\d]?(?=\s|$)"#
    /// "9.4 Kg x 4500", atau "Tx" dari "1x" yang salah baca. Nama barangnya ada di baris atas.
    private static let calculation = #"^([\d.,]+\s?(kg|g|pcs)?\s?x\b.*|\w?x)$"#

    public init?(lines: [String], total: Int) {
        // Total bisa tertulis lebih dari sekali, misalnya "TOTAL PAID" di bawah uang tunai. Yang dipakai adalah
        // baris pertama yang jumlah barang di atasnya cocok.
        let ends = lines.indices.filter {
            PaperReceiptRules.value(after: PaperReceiptRules.totalLabel, at: $0, in: lines) == total && !lines[$0].matches(Self.subtotal)
        }
        guard let receipt = ends.lazy.compactMap({ Self(body: lines[..<$0], total: total) }).first else { return nil }
        self = receipt
    }

    private init?(body: ArraySlice<String>, total: Int) {
        var isSummary = false
        /// Baris tanpa harga: nama barang berikutnya, atau sambungan nama barang sebelumnya.
        var loose: [String] = []
        /// Harga di baris kode barang, yang nama barangnya baru ada di baris berikutnya.
        var pendingAmount: Int?
        for original in body.map(\.trimmed) {
            let line = original.replacingOccurrences(
                of: Self.itemCode, with: "", options: [.regularExpression, .caseInsensitive]).trimmed
            if line != original, items.isEmpty { loose = [] }
            if line.isEmpty { continue }
            if line != original, RupiahParser.isAmountOnly(line) {
                pendingAmount = RupiahParser.parse(line)
                continue
            }
            if let amount = pendingAmount {
                pendingAmount = nil
                items.append(Row(name: line, amount: amount))
                continue
            }
            if line.matches(Self.subtotal) || line.matches(PaperReceiptRules.totalLabel) {
                continueLastName(with: loose)
                loose = []
                isSummary = true
                continue
            }
            if line.matches(Self.ignored) || ReceiptDateParser.parse(line) != nil {
                loose = []
                continue
            }
            if let detail = Self.unitDetail(line) {
                if let name = loose.popLast() {
                    // Harganya hanya tertulis sebagai harga satuan di bawah nama barang.
                    continueLastName(with: loose)
                    items.append(Row(name: name, quantity: detail.quantity, amount: detail.quantity * detail.price))
                    loose = []
                } else if let last = items.indices.last, detail.quantity * detail.price == items[last].amount { items[last].quantity = detail.quantity }
                continue
            }
            guard var row = Self.row(line, isSummary: isSummary) else {
                if line.matches(#"\p{L}{2}"#) { loose.append(line) }
                continue
            }
            if let name = loose.last, !row.name.matches(#"\p{L}{2}"#) || row.name.matches(Self.calculation) {
                continueLastName(with: loose.dropLast())
                row.name = name
            } else {
                guard row.name.matches(#"\p{L}{2}"#) else { return nil }
                continueLastName(with: loose)
            }
            loose = []
            if isSummary || line.matches(Self.extra) { extras.append(row) } else { items.append(row) }
        }
        guard !items.isEmpty else { return nil }
        if !balance(to: total) {
            let rest = total - (items + extras).reduce(0) { $0 + $1.amount }
            guard abs(rest) < Self.smallestCoin, body.contains(where: { $0.matches("rounding|pembulatan") }),
                  !extras.contains(where: { $0.name.matches("rounding|pembulatan") }) else { return nil }
            extras.append(Row(name: "Pembulatan", amount: rest))
        }

    }

    private mutating func continueLastName(with loose: some Collection<String>) {
        guard !loose.isEmpty, let last = items.indices.last else { return }
        items[last].name = ([items[last].name] + Array(loose)).joined(separator: " ")
    }

    /// Pembulatan sering dicetak tanpa tanda minus, jadi tandanya dipilih yang membuat jumlahnya cocok.
    private mutating func balance(to total: Int) -> Bool {
        let sum = (items + extras).reduce(0) { $0 + $1.amount }
        if abs(sum - total) <= Self.tolerance { return true }
        guard let rounding = extras.firstIndex(where: { $0.name.matches("rounding|pembulatan") }) else { return false }
        extras[rounding].amount.negate()
        return abs(sum + 2 * extras[rounding].amount - total) <= Self.tolerance
    }

    /// "2x @21.000": rincian barang di baris atasnya, tanpa jumlah harga.
    private static func unitDetail(_ line: String) -> (quantity: Int, price: Int)? {
        guard line.matches(#"^\d{1,2}\s?x\s?@\s?[\d.,]+$"#), let at = line.firstIndex(of: "@"),
              let quantity = Int(line.prefix { $0.isNumber }), let price = RupiahParser.parse(String(line[at...])) else { return nil }
        return (quantity, price)
    }

    // MARK: Satu baris

    private static func row(_ line: String, isSummary: Bool) -> Row? {
        var rest = line.replacingOccurrences(of: #"(?<=\d[.,])\s+(?=\d{3}\b)"#, with: "", options: .regularExpression)
        let isRounding = line.matches("rounding|pembulatan")
        guard let last = takeNumber(from: &rest, smallest: isRounding ? 1 : 100), !last.isUnit else { return nil }
        var amount = last.value
        let priceEnd = rest
        let price = takeNumber(from: &rest)
        if amount == nil {
            // "8,800 8,80": kolom terakhir terpotong, harga satuannya utuh.
            guard let price, let value = price.value, price.digits.hasPrefix(last.digits) else { return nil }
            amount = value
        } else if !isSummary, !last.isGrouped, !priceEnd.matches(#"\d$"#) {
            // "Jakarta 10410" bukan harga. "1 300 300" harga.
            return nil
        }
        guard let amount else { return nil }

        var quantity: Int?
        if let value = price?.value {
            let taken = takeQuantity(from: &rest)
            if value * (taken ?? 1) == abs(amount) || price?.isUnit == true && amount % value == 0 {
                quantity = taken ?? (price?.isUnit == true ? amount / value : nil)
            } else {
                rest = priceEnd
                quantity = takeQuantity(from: &rest)
            }
        } else {
            rest = priceEnd
            quantity = takeQuantity(from: &rest)
        }
        // Kode barang bukan bagian dari nama.
        let name = rest.replacingOccurrences(of: #"\brp\s?\d.*$|\S*\d{5,}\S*"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: CharacterSet(charactersIn: " :.-•@="))
        return Row(name: name, quantity: quantity, amount: last.isNegative ? -amount : amount)
    }

    private struct Number {
        /// `nil` kalau ada digit yang tidak terbaca.
        var value: Int?
        var digits: String
        var isGrouped: Bool
        var isNegative: Bool
        /// Ditulis dengan "@", jadi pasti harga satuan.
        var isUnit: Bool
    }

    /// Mengambil angka di ujung kanan. Angka di bawah 100 dianggap jumlah barang atau harga yang terpotong.
    private static func takeNumber(from text: inout String, smallest: Int = 100) -> Number? {
        guard let range = text.firstMatch(#"(@\s?)?[(-]?(rp\.?\s?)?-?\d[\d.,]*\)?-?\s*$"#) else { return nil }
        // Angka yang menempel ke huruf, seperti "BLG100", bagian dari nama.
        if range.lowerBound > text.startIndex, text[text.index(before: range.lowerBound)].isLetter { return nil }
        let token = String(text[range]).trimmed
        let digits = token.filter(\.isNumber)
        guard digits.count >= String(smallest).count else { return nil }
        let value = RupiahParser.parse(token.trimmingCharacters(in: CharacterSet(charactersIn: "()-@ ")))
        text = String(text[..<range.lowerBound]).trimmed
        return Number(value: value.flatMap { $0 >= smallest ? $0 : nil }, digits: digits, isGrouped: token.matches(#"\d[.,]\d"#),
                      isNegative: token.matches(#"[(-]"#), isUnit: token.hasPrefix("@"))
    }

    /// "x2", "2 x", atau "2" di ujung kanan.
    private static func takeQuantity(from text: inout String) -> Int? {
        // Angka 1 sering terbaca sebagai huruf l.
        if let one = text.firstMatch(#"\sx\s?[l|i]$"#) {
            text = String(text[..<one.lowerBound]).trimmed
            return 1
        }
        guard let range = text.firstMatch(#"(x\s?\d{1,2}|(^|\s)\d{1,2}\s?x?)$"#) else { return nil }
        let quantity = Int(text[range].filter(\.isNumber))
        text = String(text[..<range.lowerBound]).trimmed
        return quantity
    }
}
