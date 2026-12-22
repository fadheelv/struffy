import ReceiptKit
import SwiftData
import SwiftUI

struct SummaryView: View {
    @Query private var transactions: [Transaction]
    @State private var month = Date.now

    var body: some View {
        let rows = monthlySummary(transactions, month: Calendar.jakarta.dateComponents([.year, .month], from: month))
        let total = rows.reduce(0) { $0 + $1.amount }
        List {
            Section {
                HStack {
                    step(-1, "chevron.left", "Bulan sebelumnya")
                    Text(month.monthTitle).font(.headline).frame(maxWidth: .infinity)
                    step(1, "chevron.right", "Bulan berikutnya").disabled(isCurrentMonth)
                }
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                LabeledContent("Total") {
                    Text(Rupiah.format(total)).monospacedDigit().bold().foregroundStyle(.primary)
                }
            }
            Section("Per kategori") {
                if rows.isEmpty { Text("Belum ada pengeluaran di bulan ini.").foregroundStyle(.secondary) }
                ForEach(rows, id: \.category) { row in
                    CategoryBar(category: row.category, amount: row.amount, share: Double(row.amount) / Double(max(total, 1)))
                }
            }
        }
        .navigationTitle("Rekap")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var isCurrentMonth: Bool {
        Calendar.jakarta.isDate(month, equalTo: .now, toGranularity: .month)
    }

    private func step(_ value: Int, _ icon: String, _ label: String) -> some View {
        Button {
            month = Calendar.jakarta.date(byAdding: .month, value: value, to: month) ?? month
        } label: {
            Image(systemName: icon).frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}

private struct CategoryBar: View {
    let category: String
    let amount: Int
    let share: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(category, systemImage: Theme.icon(for: category))
                Spacer()
                Text(Rupiah.format(amount)).monospacedDigit()
            }
            HStack(spacing: 10) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary)
                        Capsule().fill(Theme.accent).frame(width: max(proxy.size.width * share, 6))
                    }
                }
                .frame(height: 6)
                Text(share, format: .percent.precision(.fractionLength(0)))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
