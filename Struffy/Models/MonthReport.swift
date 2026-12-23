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

    /// Isi satu kategori di Rekap, terbesar dulu. Kalau sama, yang terbaru dulu.
    func transactions(in category: String) -> [Transaction] {
        transactions
            .filter { $0.category == category }
            .sorted { ($0.spent, $0.date, $0.createdAt) > ($1.spent, $1.date, $1.createdAt) }
    }

    var days: [(date: Date, transactions: [Transaction])] {
        Dictionary(grouping: transactions, by: \.date)
            .map { (date: $0.key, transactions: $0.value) }
            .sorted { $0.date > $1.date }
    }

    struct Day {
        let number: Int
        let date: Date
        /// Terbaru dulu.
        let transactions: [Transaction]
        /// Terbesar dulu.
        let categories: [String]
        var total: Int { transactions.reduce(0) { $0 + $1.spent } }
    }

    /// Kalender bulan ini, Senin di kolom pertama. `nil` untuk kotak di luar bulannya.
    var weeks: [[Day?]] {
        let calendar = Calendar.jakarta
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        // Hari Minggu bernilai 1, jadi digeser supaya Senin menjadi 0.
        let leading = (calendar.component(.weekday, from: month) + 5) % 7
        let groups = Dictionary(grouping: transactions) { calendar.component(.day, from: $0.date) }
        let parts = calendar.dateComponents([.year, .month], from: month)
        return stride(from: 1 - leading, through: count, by: 7).map { start in
            (start..<start + 7).map { number in
                guard (1...count).contains(number),
                      let date = calendar.date(byAdding: .day, value: number - 1, to: month) else { return nil }
                let list = groups[number] ?? []
                return Day(number: number, date: date, transactions: list,
                           categories: monthlySummary(list, month: parts).map(\.category))
            }
        }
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

/// Selisih belanja dengan bulan sebelumnya, untuk kalimat maskot di Rekap.
struct MonthComparison {
    /// Negatif berarti lebih hemat.
    let difference: Int
    let text: String

    /// Bulan berjalan dibandingkan sampai tanggal yang sama, supaya awal bulan tidak selalu terlihat hemat.
    /// `nil` kalau salah satu bulannya kosong, atau pencatatan baru dimulai di tengah bulan sebelumnya.
    init?(_ all: [Transaction], month: Date, today: Date = .now) {
        let calendar = Calendar.jakarta
        guard let current = calendar.dateInterval(of: .month, for: month),
              let previousDay = calendar.date(byAdding: .day, value: -1, to: current.start),
              let previous = calendar.dateInterval(of: .month, for: previousDay),
              let firstRecord = all.map(\.date).min(),
              let settled = calendar.date(byAdding: .day, value: 7, to: previous.start), firstRecord < settled
        else { return nil }

        let day = calendar.component(.day, from: today)
        let lastDay = calendar.range(of: .day, in: .month, for: current.start)?.count ?? 31
        let isPartial = current.contains(today) && day < lastDay
        let spent = { (interval: DateInterval) in
            all.filter { $0.date >= interval.start && $0.date < interval.end }
                .filter { !isPartial || calendar.component(.day, from: $0.date) <= day }
                .reduce(0) { $0 + $1.spent }
        }
        let (now, before) = (spent(current), spent(previous))
        guard now > 0, before > 0 else { return nil }

        difference = now - before
        let name = previous.start.monthName
        let change = difference == 0
            ? "belanjamu sama dengan \(name)."
            : "\(Rupiah.format(abs(difference))) lebih \(difference < 0 ? "hemat" : "banyak") dari \(name)."
        text = isPartial ? "Sampai tanggal \(day), \(change)" : change.prefix(1).uppercased() + change.dropFirst()
    }
}
