import Charts
import ReceiptKit
import SwiftData
import SwiftUI

struct SummaryView: View {
    @Query private var transactions: [Transaction]
    @State private var month: Date
    @State private var selectedDay: Int?

    init(month: Date = .now) { _month = State(initialValue: month) }

    var body: some View {
        let report = MonthReport(transactions, month: month)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                monthPicker
                VStack(alignment: .leading, spacing: 0) {
                    Text(caption(report)).font(.subheadline.weight(.medium)).foregroundStyle(Theme.fadedInk)
                    Text(Rupiah.format(shownAmount(report)))
                        .receiptTotal(size: 92)
                        .contentTransition(.numericText(value: Double(shownAmount(report))))
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                }
                .accessibilityElement(children: .combine)
                if report.transactions.isEmpty {
                    DashedRule()
                    Text("Belum ada pengeluaran di bulan ini.")
                        .foregroundStyle(Theme.fadedInk)
                        .padding(.bottom, 40)
                } else {
                    note(report)
                    DailyChart(report: report, selectedDay: $selectedDay)
                    DashedRule()
                    ForEach(report.categories) { CategoryLine(category: $0, total: report.total) }
                    DashedRule()
                    facts(report)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 28)
            .paper()
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .animation(.snappy, value: month)
        }
        .scrollIndicators(.hidden)
        .counterScreen()
        .navigationTitle("Rekap")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: month) { selectedDay = nil }
    }

    /// Jawaban singkat dari maskot, sebelum grafiknya. Tanpa bulan pembanding, ia menyebut kategori terbesar.
    @ViewBuilder private func note(_ report: MonthReport) -> some View {
        let comparison = MonthComparison(transactions, month: month)
        if let text = comparison?.text ?? report.categories.first.map({ "Paling banyak untuk \($0.name)." }) {
            HStack(spacing: 14) {
                Mascot(mood: (comparison?.difference ?? 0) < 0 ? .happy : .ready, height: 52)
                Text(text)
                    .font(.callout.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var monthPicker: some View {
        HStack {
            step(-1, "chevron.left", "Bulan sebelumnya")
            Text(month.monthTitle).font(.headline).frame(maxWidth: .infinity)
            step(1, "chevron.right", "Bulan berikutnya").disabled(isCurrentMonth).opacity(isCurrentMonth ? 0.25 : 1)
        }
    }

    private func facts(_ report: MonthReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            fact("Rata-rata per hari", Rupiah.format(report.averagePerDay))
            if let biggest = report.biggest {
                fact("Belanja terbesar", Rupiah.format(biggest.spent), detail: biggest.merchant)
            }
            if let top = report.mostVisited {
                fact("Paling sering", "\(top.count) kali", detail: top.merchant)
            }
        }
    }

    private func fact(_ title: String, _ value: String, detail: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Theme.fadedInk)
                if let detail { Text(detail).fontWeight(.medium).lineLimit(1) }
            }
            Spacer()
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    /// Selama satu hari dipilih di grafik, angka besarnya mengikuti hari itu.
    private func shownAmount(_ report: MonthReport) -> Int {
        guard let selectedDay else { return report.total }
        return report.transactions
            .filter { Calendar.jakarta.component(.day, from: $0.date) == selectedDay }
            .reduce(0) { $0 + $1.spent }
    }

    private func caption(_ report: MonthReport) -> String {
        guard let selectedDay else { return "Total dari \(report.transactions.count) transaksi" }
        return "Tanggal \(selectedDay)"
    }

    private var isCurrentMonth: Bool {
        Calendar.jakarta.isDate(month, equalTo: .now, toGranularity: .month)
    }

    private func step(_ value: Int, _ icon: String, _ label: String) -> some View {
        Button {
            month = Calendar.jakarta.date(byAdding: .month, value: value, to: month) ?? month
        } label: {
            Image(systemName: icon).font(.headline).frame(width: 44, height: 44)
        }
        .foregroundStyle(Theme.accent)
        .accessibilityLabel(label)
    }
}

/// Belanja per tanggal, ditumpuk per kategori. Tahan dan geser untuk melihat satu hari.
private struct DailyChart: View {
    let report: MonthReport
    @Binding var selectedDay: Int?

    private var dayCount: Int { Calendar.jakarta.range(of: .day, in: .month, for: report.month)?.count ?? 31 }

    var body: some View {
        Chart(report.transactions) { transaction in
            let day = Calendar.jakarta.component(.day, from: transaction.date)
            BarMark(x: .value("Tanggal", day), y: .value("Belanja", transaction.spent), width: .fixed(7))
                .foregroundStyle(Theme.color(for: transaction.category))
                .opacity(selectedDay == nil || selectedDay == day ? 1 : 0.3)
        }
        .chartXScale(domain: 0.5...Double(dayCount) + 0.5)
        .chartXAxis {
            AxisMarks(values: [1, 8, 15, 22, 29]) {
                // Labelnya dipusatkan di bawah batang tanggalnya.
                AxisValueLabel(anchor: .top).foregroundStyle(Theme.fadedInk)
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Theme.rule.opacity(0.6))
                AxisValueLabel {
                    if let amount = value.as(Int.self) { Text(Self.short(amount)).foregroundStyle(Theme.fadedInk) }
                }
            }
        }
        .chartXSelection(value: Binding(
            get: { selectedDay },
            set: { selectedDay = $0.map { min(max($0, 1), dayCount) } }))
        .frame(height: 150)
        .accessibilityLabel("Grafik belanja per tanggal")
    }

    /// "250 rb" atau "1,5 jt"
    private static func short(_ amount: Int) -> String {
        guard amount >= 1_000_000 else { return amount == 0 ? "0" : "\(amount / 1000) rb" }
        let millions = Double(amount) / 1_000_000
        return millions.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "id_ID"))) + " jt"
    }
}

private struct CategoryLine: View {
    let category: MonthReport.Category
    let total: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDrawn = false

    private var share: Double { Double(category.amount) / Double(max(total, 1)) }

    var body: some View {
        HStack(spacing: 12) {
            CategoryBadge(category: category.name)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(category.name).fontWeight(.medium).lineLimit(1)
                    Spacer()
                    Text(Rupiah.format(category.amount)).fontWeight(.semibold).monospacedDigit()
                }
                GeometryReader { proxy in
                    Rectangle()
                        .fill(Theme.color(for: category.name))
                        .frame(width: isDrawn ? max(proxy.size.width * share, 4) : 0)
                }
                .frame(height: 6)
                HStack {
                    Text("\(category.count) transaksi")
                    Spacer()
                    Text(share, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(Theme.fadedInk)
            }
        }
        .accessibilityElement(children: .combine)
        .onAppear { withAnimation(reduceMotion ? nil : .snappy(duration: 0.6).delay(0.15)) { isDrawn = true } }
    }
}
