import Foundation
import ReceiptKit

/// Isian yang sedang diubah di layar Cek hasil dan Detail, dengan satu aturan simpan untuk keduanya.
struct ReceiptDraft: Equatable {
    static let unnamedMerchant = "Tanpa nama"

    /// Kosong kalau nama toko tidak terbaca.
    var merchant: String
    /// `nil` kalau tidak terbaca, supaya pengguna memilih sendiri dan tanggalnya tidak ditebak.
    var date: Date?
    var total: Int?
    var adminFee: Int?
    var category: String

    init(fields: ReceiptFields, category: String) {
        merchant = fields.merchant == Self.unnamedMerchant ? "" : fields.merchant
        date = fields.date.flatMap(Calendar.jakarta.date(from:))
        total = fields.total
        adminFee = fields.adminFee
        self.category = category
    }

    init(transaction: Transaction) {
        merchant = transaction.merchant == Self.unnamedMerchant ? "" : transaction.merchant
        date = transaction.date
        total = transaction.total
        adminFee = transaction.adminFee
        category = transaction.category
    }

    /// Alasan belum bisa disimpan, atau `nil`.
    func problem(today: Date = .now) -> String? {
        guard let total, total > 0 else { return "Isi total dulu" }
        guard let date else { return "Isi tanggal dulu" }
        let calendar = Calendar.jakarta
        if calendar.startOfDay(for: date) > calendar.startOfDay(for: today) { return "Tanggal tidak boleh di masa depan" }
        return nil
    }

    func fields(source: PaymentSource) -> ReceiptFields {
        let name = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        return ReceiptFields(
            merchant: name.isEmpty ? Self.unnamedMerchant : name,
            date: date.map { Calendar.jakarta.dateComponents([.year, .month, .day], from: $0) },
            total: total, adminFee: adminFee, source: source)
    }
}
