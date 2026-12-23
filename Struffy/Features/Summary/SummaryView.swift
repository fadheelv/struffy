import Charts
import ReceiptKit
import SwiftData
import SwiftUI

struct SummaryView: View {
    @Query private var transactions: [Transaction]
    @State private var month: Date
    @State private var selectedDay: Int?
    /// Hanya satu kategori yang terbuka, supaya kategori lain tetap mudah dibandingkan.
    @State private var openCategory: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(month: Date = .now) { _month = State(initialValue: month) }

    var body: some View {
        let report = MonthReport(transactions, month: month)
        ScrollViewReader { scroll in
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
                        ForEach(report.categories) { category in
                            CategorySection(
                                category: category, total: report.total,
                                transactions: openCategory == category.name ? report.transactions(in: category.name) : []
                            ) {
                                withAnimation(reduceMotion ? nil : .snappy) {
                                    openCategory = openCategory == category.name ? nil : category.name
                                }
                            }
                            .id(category.name)
                        }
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
            // Daftar yang terbuka di tepi bawah layar digeser secukupnya sampai terlihat.
            .onChange(of: openCategory) { _, name in
                guard let name else { return }
                Task { withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(name) } }
            }
        }
        .counterScreen()
        .navigationTitle("Rekap")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: month) {
            selectedDay = nil
            openCategory = nil
        }
        .sensoryFeedback(.selection, trigger: openCategory)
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
            Text(value).fontWeight(.semibold).monospacedDigit().lineLimit(1).layoutPriority(1)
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

/// Satu kategori yang bisa diketuk untuk melihat transaksinya. `transactions` kosong selama tertutup.
private struct CategorySection: View {
    let category: MonthReport.Category
    let total: Int
    let transactions: [Transaction]
    let toggle: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var isOpen: Bool { !transactions.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: toggle) {
                CategoryLine(category: category, total: total, isOpen: isOpen).contentShape(Rectangle())
            }
            .buttonStyle(RowButtonStyle())
            .accessibilityValue(isOpen ? "Terbuka" : "Tertutup")
            .accessibilityHint(isOpen ? "Menutup daftar transaksi" : "Menampilkan daftar transaksi")
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(transactions) { transaction in
                        if transaction.id != transactions.first?.id { DashedRule() }
                        NavigationLink(value: HomeView.Route.detail(transaction)) { row(transaction) }
                            .buttonStyle(RowButtonStyle())
                    }
                }
                .padding(.horizontal, 14)
                .background(Theme.color(for: category.name).opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                .transition(.opacity)
            }
        }
    }

    private func row(_ transaction: Transaction) -> some View {
        HStack(spacing: 10) {
            nameAndAmount(typeSize, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(transaction.merchant).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(transaction.date.dayTitle).font(.caption).foregroundStyle(Theme.fadedInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(Rupiah.format(transaction.spent)).font(.subheadline.weight(.semibold)).monospacedDigit().layoutPriority(1)
            }
            Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Theme.fadedInk)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Di ukuran teks besar nominal pindah ke bawah nama, supaya angkanya tidak terpotong.
private func nameAndAmount(_ typeSize: DynamicTypeSize, spacing: CGFloat, @ViewBuilder content: () -> some View) -> some View {
    let layout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: spacing))
    return layout(content)
}

private struct CategoryLine: View {
    let category: MonthReport.Category
    let total: Int
    let isOpen: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isDrawn = false

    private var share: Double { Double(category.amount) / Double(max(total, 1)) }

    var body: some View {
        HStack(spacing: 12) {
            CategoryBadge(category: category.name)
            VStack(alignment: .leading, spacing: 6) {
                nameAndAmount(typeSize, spacing: 8) {
                    Text(category.name).fontWeight(.semibold).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Text(Rupiah.format(category.amount)).fontWeight(.semibold).monospacedDigit().layoutPriority(1)
                }
                GeometryReader { proxy in
                    Rectangle()
                        .fill(Theme.color(for: category.name))
                        .frame(width: isDrawn ? max(proxy.size.width * share, 4) : 0)
                }
                .frame(height: 6)
                HStack {
                    HStack(spacing: 5) {
                        Text("\(category.count) transaksi")
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold)).rotationEffect(.degrees(isOpen ? -180 : 0))
                    }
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
