import Foundation
import ReceiptKit
import SwiftData

/// Isi widget. Nilai biasa, bukan `Transaction`, karena objek SwiftData tidak boleh dipakai setelah databasenya ditutup.
struct WidgetContent {
    struct Item {
        let merchant: String
        let category: String
        let amount: Int
    }

    /// "Desember"
    let month: String
    let total: Int
    let count: Int
    let bars: [MonthReport.Bar]
    /// Dua transaksi terbaru bulan ini.
    let recent: [Item]
    /// Hasil baca yang belum dicek.
    let pending: Int

    /// Dihitung lewat `MonthReport`, supaya angkanya selalu sama dengan Beranda.
    init(_ transactions: [Transaction], pending: Int, today: Date = .now) {
        let report = MonthReport(transactions, month: today, today: today)
        month = report.month.monthName
        total = report.total
        count = report.transactions.count
        bars = report.bars
        recent = report.transactions.prefix(2).map { Item(merchant: $0.merchant, category: $0.category, amount: $0.spent) }
        self.pending = pending
    }

    /// Satu isi untuk tiap hari di `days`. Database hanya dibaca, karena yang boleh menyimpan cuma aplikasi dan Share Extension.
    /// Database yang belum ada berarti belum ada catatan. Database yang gagal dibaca melempar error, supaya tidak tampil Rp0.
    static func load(store: URL = SharedStore.storeURL, drafts: PendingStore = .shared, days: [Date]) throws -> [WidgetContent] {
        let pending = drafts.count
        guard let first = days.min(), FileManager.default.fileExists(atPath: store.path) else {
            return days.map { WidgetContent([], pending: pending, today: $0) }
        }
        let start = Calendar.jakarta.dateInterval(of: .month, for: first)?.start ?? first
        let container = try ModelContainer(
            for: Transaction.self, MerchantCategory.self, configurations: ModelConfiguration(url: store, allowsSave: false))
        let transactions = try ModelContext(container).fetch(
            FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= start }))
        return days.map { WidgetContent(transactions, pending: pending, today: $0) }
    }
}

/// Alamat yang dibuka tombol di widget. Skemanya tidak didaftarkan di Info.plist, jadi aplikasi lain tidak bisa memakainya.
enum WidgetLink {
    static let camera = URL(string: "struffy-widget://foto")!
}
