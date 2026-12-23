import Foundation
import ReceiptKit

/// Semua angka satu bulan yang tampil di Beranda dan Rekap, dihitung di satu tempat supaya keduanya selalu sama.
struct MonthReport: Identifiable {
    struct Category: Identifiable {
        let name: String
        let amount: Int
        let count: Int
        var id: String { name }
    }

    /// Awal bulan di Asia/Jakarta.
    let month: Date
    /// Terbaru dulu.
    let transactions: [Transaction]
    /// Terbesar dulu.
    let categories: [Category]
    let total: Int
    /// Bulan berjalan hanya dibagi hari yang sudah lewat, supaya rata-ratanya tidak terlihat terlalu kecil.
    let averagePerDay: Int

    var id: Date { month }

    init(_ all: [Transaction], month: Date, today: Date = .now) {
        let calendar = Calendar.jakarta
        let parts = calendar.dateComponents([.year, .month], from: month)
        let start = calendar.date(from: parts) ?? month
        let inMonth = all.filter { calendar.isDate($0.date, equalTo: start, toGranularity: .month) }
        let counts = Dictionary(grouping: inMonth, by: \.category).mapValues(\.count)

        self.month = start
        transactions = inMonth.sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
        categories = monthlySummary(inMonth, month: parts)
            .map { Category(name: $0.category, amount: $0.amount, count: counts[$0.category] ?? 0) }
        total = inMonth.reduce(0) { $0 + $1.spent }

        let isCurrent = calendar.isDate(start, equalTo: today, toGranularity: .month)
        let days = isCurrent
            ? calendar.component(.day, from: today)
            : calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        averagePerDay = total / max(days, 1)
    }

    /// Bulan ini selalu ada walau kosong. Bulan lama hanya yang punya catatan.
    static func history(_ all: [Transaction], today: Date = .now) -> [MonthReport] {
        let calendar = Calendar.jakarta
        let start = { (date: Date) in calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date }
        let groups = Dictionary(grouping: all) { start($0.date) }
        return Set(groups.keys).union([start(today)])
            .sorted(by: >)
            .map { MonthReport(groups[$0] ?? [], month: $0, today: today) }
    }

    var days: [(date: Date, transactions: [Transaction])] {
        Dictionary(grouping: transactions, by: \.date)
            .map { (date: $0.key, transactions: $0.value) }
            .sorted { $0.date > $1.date }
    }

    struct Bar {
        let title: String
        let category: String
        let amount: Int
    }

    /// Batang untuk kode batang belanja, dari awal bulan. Lebih dari 40 batang terlalu tipis untuk dilihat
    /// dan dipilih jari, jadi digabung per kategori.
    var bars: [Bar] {
        guard transactions.count <= 40 else {
            return categories.map { Bar(title: $0.name, category: $0.name, amount: $0.amount) }
        }
        return transactions.reversed().map {
            Bar(title: "\($0.merchant), \($0.date.dateTitle)", category: $0.category, amount: $0.spent)
        }
    }

    var biggest: Transaction? { transactions.max { $0.spent < $1.spent } }

    /// Toko yang didatangi minimal dua kali. Struk tanpa nama tidak dihitung sebagai satu toko.
    var mostVisited: (merchant: String, count: Int)? {
        let named = transactions.filter { $0.merchant != ReceiptDraft.unnamedMerchant }
        let groups = Dictionary(grouping: named) { Categorizer.key(for: $0.merchant) }.values
        guard let top = groups.max(by: { ($0.count, $1[0].merchant) < ($1.count, $0[0].merchant) }), top.count > 1
        else { return nil }
        // Ejaan dari kunjungan pertama, supaya namanya tidak berganti-ganti.
        return (top[top.count - 1].merchant, top.count)
    }
}
