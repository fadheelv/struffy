import Foundation
import ReceiptKit
import SwiftData

@Model
final class Transaction {
    var id: UUID
    var merchant: String
    /// Awal hari di Asia/Jakarta.
    var date: Date
    /// Rupiah, belum termasuk `adminFee`.
    var total: Int
    var adminFee: Int?
    var category: String
    /// `PaymentSource.rawValue`.
    var source: String
    var photoFilename: String?
    var createdAt: Date
    /// Baris OCR asli, untuk ekspor fixture.
    var ocrLines: [String]

    var spent: Int { total + (adminFee ?? 0) }

    init(
        merchant: String, date: Date, total: Int, adminFee: Int? = nil, category: String, source: String,
        photoFilename: String? = nil, ocrLines: [String] = [], createdAt: Date = .now
    ) {
        self.id = UUID()
        self.merchant = merchant
        self.date = date
        self.total = total
        self.adminFee = adminFee
        self.category = category
        self.source = source
        self.photoFilename = photoFilename
        self.createdAt = createdAt
        self.ocrLines = ocrLines
    }
}

/// Pengeluaran per kategori dalam satu bulan, dari yang terbesar.
func monthlySummary(
    _ txs: [Transaction], month: DateComponents, calendar: Calendar = .jakarta
) -> [(category: String, amount: Int)] {
    let inMonth = txs.filter {
        let date = calendar.dateComponents([.year, .month], from: $0.date)
        return date.year == month.year && date.month == month.month
    }
    return Dictionary(grouping: inMonth, by: \.category)
        .map { (category: $0.key, amount: $0.value.reduce(0) { $0 + $1.spent }) }
        .sorted { ($1.amount, $0.category) < ($0.amount, $1.category) }
}
