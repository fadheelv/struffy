import Foundation

public enum InputKind: Equatable { case camera, screenshot }

public enum PaymentSource: String, Codable, Equatable {
    case paperReceipt, gopay, dana, ovo, shopeepay, bank, unknownScreenshot
}

public struct ReceiptFields: Equatable, Codable {
    /// Tidak pernah kosong; "Tanpa nama" bila tak terbaca.
    public var merchant: String
    /// Hanya year, month, day.
    public var date: DateComponents?
    /// Rupiah.
    public var total: Int?
    /// Rupiah, hanya untuk screenshot.
    public var adminFee: Int?
    public var source: PaymentSource

    public init(merchant: String, date: DateComponents?, total: Int?, adminFee: Int?, source: PaymentSource) {
        self.merchant = merchant
        self.date = date
        self.total = total
        self.adminFee = adminFee
        self.source = source
    }
}

public enum ReviewReason: Equatable, Codable {
    case totalMissing, totalAmbiguous([Int]), dateMissing, dateInFuture, unknownScreenshotSource
    /// Pembayaran ke virtual account dompet digital. Bisa jadi isi saldo milik sendiri, bisa juga membayar orang lain.
    case possibleTopUp
}

public enum RejectReason: Equatable { case incomingMoney }

public enum ParseOutcome: Equatable {
    case confident(ReceiptFields)
    case needsReview(ReceiptFields, [ReviewReason])
    case rejected(RejectReason)
}

public extension Calendar {
    /// Kalender acuan aplikasi: gregorian, zona waktu Asia/Jakarta.
    static var jakarta: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        return calendar
    }
}

/// Satu blok teks hasil OCR. Koordinat dinormalisasi 0–1 dengan asal di kiri atas.
public struct TextBox: Equatable {
    public var text: String
    public var minX: Double
    public var minY: Double
    public var maxX: Double
    public var maxY: Double
    /// Kemiringan teks (dy/dx). Positif berarti makin ke kanan makin turun.
    public var slope: Double

    public init(text: String, minX: Double, minY: Double, maxX: Double, maxY: Double, slope: Double = 0) {
        self.text = text
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
        self.slope = slope
    }
}
