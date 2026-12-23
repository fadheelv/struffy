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
    @Environment(\.dynamicTypeSize) private var typeSize

    init(month: Date = .now) { _month = State(initialValue: month) }

    var body: some View {
        let report = MonthReport(transactions, month: month)
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    monthPicker
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Total dari \(report.transactions.count) transaksi").font(.subheadline.weight(.medium)).foregroundStyle(Theme.fadedInk)
                        Text(Rupiah.format(report.total))
                            .receiptTotal(size: 80)
                            .contentTransition(.numericText(value: Double(report.total)))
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
                        SpendingCalendar(weeks: report.weeks, selectedDay: $selectedDay)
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
                VStack(spacing: 10) {
                    NavigationLink("Catat dengan ketuk dua kali", value: HomeView.Route.backTap)
                    NavigationLink("Cadangan dan ekspor", value: HomeView.Route.data)
                }
                .buttonStyle(SecondaryButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            // Daftar yang terbuka di tepi bawah layar digeser secukupnya sampai terlihat.
            .onChange(of: openCategory) { _, name in
                guard let name else { return }
                Task { withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(name) } }
            }
            .onChange(of: selectedDay) { _, day in
                guard day != nil else { return }
                Task { withAnimation(reduceMotion ? nil : .snappy) { scroll.scrollTo(SpendingCalendar.listID) } }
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
        .sensoryFeedback(.selection, trigger: selectedDay)
    }

    /// Jawaban singkat dari maskot, sebelum rinciannya. Tanpa bulan pembanding, ia menyebut kategori terbesar.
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
        nameAndAmount(typeSize, spacing: 8, alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Theme.fadedInk)
                if let detail { Text(detail).fontWeight(.medium).lineLimit(typeSize.isAccessibilitySize ? 2 : 1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(value).fontWeight(.semibold).monospacedDigit().lineLimit(1).layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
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

/// Kalender bulan itu. Tanggal yang ada belanjanya ditandai struk kecil dari kategori terbesarnya,
/// dan bisa diketuk untuk melihat transaksinya.
private struct SpendingCalendar: View {
    static let listID = "belanja-tanggal"

    let weeks: [[MonthReport.Day?]]
    @Binding var selectedDay: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Per tanggal").font(.headline).accessibilityAddTraits(.isHeader)
            // Grid biasa, karena LazyVGrid salah menghitung tinggi kalau barisnya tidak sama tinggi.
            Grid(horizontalSpacing: 0, verticalSpacing: 4) {
                GridRow {
                    ForEach(["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], id: \.self) {
                        Text($0).font(.caption2.weight(.medium)).foregroundStyle(Theme.fadedInk).frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                ForEach(weeks.indices, id: \.self) { week in
                    // Minggu tanpa belanja cukup setinggi angkanya.
                    let hasSpending = weeks[week].contains { $0?.transactions.isEmpty == false }
                    GridRow(alignment: .top) {
                        ForEach(0..<7, id: \.self) { column in
                            if let day = weeks[week][column] {
                                cell(day, hasSpending: hasSpending)
                            } else {
                                Color.clear.frame(height: 1)
                            }
                        }
                    }
                }
            }
            // Tujuh kolom tidak muat di ukuran teks terbesar. Daftar di bawahnya tetap ikut membesar.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            if let day = weeks.joined().compactMap({ $0 }).first(where: { $0.number == selectedDay }), !day.transactions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack { title(day); Spacer(); amount(day) }
                        VStack(alignment: .leading) { title(day); amount(day) }
                    }
                    .accessibilityElement(children: .combine)
                    TransactionLinks(transactions: day.transactions, color: Theme.accent, showsCategory: true)
                }
                .id(Self.listID)
                .transition(.opacity)
            }
        }
    }

    private func title(_ day: MonthReport.Day) -> some View {
        Text(day.date.dayTitle).font(.subheadline.weight(.semibold))
    }

    private func amount(_ day: MonthReport.Day) -> some View {
        Text(Rupiah.format(day.total)).font(.subheadline.weight(.semibold)).monospacedDigit()
    }

    @ViewBuilder private func cell(_ day: MonthReport.Day, hasSpending: Bool) -> some View {
        if day.transactions.isEmpty {
            number(day, .regular, Theme.fadedInk).padding(.vertical, 4).accessibilityHidden(true)
        } else {
            let isSelected = selectedDay == day.number
            Button {
                withAnimation(reduceMotion ? nil : .snappy) { selectedDay = isSelected ? nil : day.number }
            } label: {
                VStack(spacing: 3) {
                    number(day, .bold, Theme.ink)
                    CategoryBadge(category: day.categories[0], size: 28)
                        .background {
                            // Kategori kedua mengintip di belakangnya.
                            if day.categories.count > 1 {
                                TornPaper(edges: .bottom).fill(Theme.color(for: day.categories[1]))
                                    .padding(2).rotationEffect(.degrees(14)).offset(x: 4)
                            }
                        }
                }
                .padding(.vertical, 4)
                .background(Theme.accent.opacity(isSelected ? 0.14 : 0), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(day.date.dayTitle)
            .accessibilityValue("\(day.transactions.count) transaksi, \(Rupiah.format(day.total))")
            .accessibilityHint(isSelected ? "Menutup daftar transaksi" : "Menampilkan daftar transaksi")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    private func number(_ day: MonthReport.Day, _ weight: Font.Weight, _ color: Color) -> some View {
        Text("\(day.number)").font(.caption.weight(weight)).monospacedDigit().foregroundStyle(color).frame(maxWidth: .infinity)
    }
}

/// Daftar transaksi yang membuka Detail, dipakai di bawah kategori dan di bawah kalender.
private struct TransactionLinks: View {
    let transactions: [Transaction]
    let color: Color
    /// Di bawah kalender tanggalnya sudah jelas, jadi yang ditulis kategorinya.
    var showsCategory = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            ForEach(transactions) { transaction in
                if transaction.id != transactions.first?.id { DashedRule() }
                NavigationLink(value: HomeView.Route.detail(transaction)) { row(transaction) }
                    .buttonStyle(RowButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private func row(_ transaction: Transaction) -> some View {
        HStack(spacing: 10) {
            if showsCategory { CategoryBadge(category: transaction.category, size: 32).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
            nameAndAmount(typeSize, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(transaction.merchant).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(showsCategory ? transaction.category : transaction.date.dayTitle).font(.caption).foregroundStyle(Theme.fadedInk)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(Rupiah.format(transaction.spent)).font(.subheadline.weight(.semibold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
            }
            Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Theme.fadedInk)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Satu kategori yang bisa diketuk untuk melihat transaksinya. `transactions` kosong selama tertutup.
private struct CategorySection: View {
    let category: MonthReport.Category
    let total: Int
    let transactions: [Transaction]
    let toggle: () -> Void

    private var isOpen: Bool { !transactions.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: toggle) {
                CategoryLine(category: category, total: total, isOpen: isOpen).contentShape(Rectangle())
            }
            .buttonStyle(RowButtonStyle())
            .accessibilityValue("\(category.count) transaksi, \(isOpen ? "terbuka" : "tertutup")")
            .accessibilityHint(isOpen ? "Menutup daftar transaksi" : "Menampilkan daftar transaksi")
            if isOpen {
                TransactionLinks(transactions: transactions, color: Theme.color(for: category.name))
                    .transition(.opacity)
            }
        }
    }
}

/// Di ukuran teks besar nominal pindah ke bawah nama, supaya angkanya tidak terpotong.
private func nameAndAmount(
    _ typeSize: DynamicTypeSize, spacing: CGFloat, alignment: VerticalAlignment = .center,
    @ViewBuilder content: () -> some View
) -> some View {
    let layout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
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
            // Di ukuran teks besar ruangnya lebih dibutuhkan angka daripada ikon.
            CategoryBadge(category: category.name).dynamicTypeSize(...DynamicTypeSize.xxLarge)
            VStack(alignment: .leading, spacing: 6) {
                nameAndAmount(typeSize, spacing: 8) {
                    Text(category.name).fontWeight(.semibold).lineLimit(typeSize.isAccessibilitySize ? 2 : 1).frame(maxWidth: .infinity, alignment: .leading)
                    Text(Rupiah.format(category.amount)).fontWeight(.semibold).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
                }
                HStack(spacing: 10) {
                    GeometryReader { proxy in
                        Rectangle()
                            .fill(Theme.color(for: category.name))
                            .frame(width: isDrawn ? max(proxy.size.width * share, 4) : 0)
                    }
                    .frame(height: 6)
                    Text(share, format: .percent.precision(.fractionLength(0))).font(.caption).monospacedDigit()
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold)).rotationEffect(.degrees(isOpen ? -180 : 0))
                }
                .foregroundStyle(Theme.fadedInk)
            }
        }
        .accessibilityElement(children: .combine)
        .onAppear { withAnimation(reduceMotion ? nil : .snappy(duration: 0.6).delay(0.15)) { isDrawn = true } }
    }
}
