import ReceiptKit
import SwiftUI

/// Kepala struk satu bulan: total besar, kode batang belanja, dan keterangan warnanya.
/// Selama kode batang dipindai, judul dan angka besarnya mengikuti transaksi di bawah sinar.
struct MonthHeader<Destination: Hashable>: View {
    let report: MonthReport
    let isCurrent: Bool
    let destination: Destination
    /// Struk pertama menampilkan maskot, jadi kode batang kosongnya tidak perlu.
    var isFirst = false
    var sweep = 0
    @Binding var gaze: CGFloat?

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scanned: Int?
    @AppStorage("hasScannedBarcode") private var hasScanned = false

    var body: some View {
        let bars = report.bars
        let bar = scanned.flatMap { bars.indices.contains($0) ? bars[$0] : nil }
        VStack(alignment: .leading, spacing: 14) {
            if report.transactions.isEmpty {
                title(bar)
                if !isFirst { BlankBarcode() }
            } else {
                NavigationLink(value: destination) { title(bar) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Lihat rekap")
                SpendingBarcode(bars: bars, height: isCurrent ? 64 : 30, scanned: $scanned, sweep: sweep)
                if isCurrent {
                    if !hasScanned {
                        Label("Tahan dan geser kode batang untuk memindai", systemImage: "barcode.viewfinder")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.accent)
                            .accessibilityHidden(true)
                    }
                    legend
                }
            }
        }
        .onChange(of: scanned) { old, new in
            gaze = new.map { bars.count > 1 ? CGFloat($0) / CGFloat(bars.count - 1) * 2 - 1 : 0 }
            // Petunjuknya hilang setelah dicoba sekali, begitu jarinya diangkat.
            if old != nil, new == nil { withAnimation { hasScanned = true } }
        }
    }

    private var size: CGFloat { isCurrent ? 92 : 56 }

    private func title(_ bar: MonthReport.Bar?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(bar?.title ?? (isCurrent ? "Pengeluaran \(report.month.monthTitle)" : report.month.monthTitle))
                    .foregroundStyle(bar == nil ? Theme.fadedInk : Theme.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                Spacer()
                if !report.transactions.isEmpty {
                    Image(systemName: "chevron.right").font(.footnote.bold()).accessibilityHidden(true)
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.fadedInk)
            ZStack(alignment: .leading) {
                // Angka panjang dikecilkan supaya muat. Tingginya dikunci, supaya isi struk tidak bergeser saat memindai.
                Text("Rp0").receiptTotal(size: size).hidden().accessibilityHidden(true)
                Text(Rupiah.format(bar?.amount ?? report.total))
                    .receiptTotal(size: size)
                    .contentTransition(.numericText(value: Double(bar?.amount ?? report.total)))
                    .animation(.snappy(duration: 0.2), value: scanned)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var legend: some View {
        FlowLayout(spacing: 6) {
            ForEach(report.categories) { category in
                HStack(spacing: 5) {
                    Circle().fill(Theme.color(for: category.name)).frame(width: 9, height: 9)
                    Text(category.name).font(.caption).foregroundStyle(Theme.fadedInk)
                }
                .padding(.trailing, 6)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Catatan satu hari di struk.
struct DaySection<Destination: Hashable>: View {
    let date: Date
    let transactions: [Transaction]
    let destination: (Transaction) -> Destination

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            DashedRule()
            HStack {
                Text(date.dayTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                if transactions.count > 1 {
                    Text(Rupiah.format(transactions.reduce(0) { $0 + $1.spent }))
                        .monospacedDigit()
                        .accessibilityLabel("Jumlah \(Rupiah.format(transactions.reduce(0) { $0 + $1.spent }))")
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Theme.fadedInk)
            .padding(.top, 12)
            ForEach(transactions) { transaction in
                NavigationLink(value: destination(transaction)) { TransactionRow(transaction: transaction) }
                    .buttonStyle(RowButtonStyle())
            }
        }
        .padding(.bottom, 8)
    }
}

private struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.45 : 1)
    }
}

private struct TransactionRow: View {
    let transaction: Transaction
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Di ukuran teks besar nominal pindah ke bawah nama toko, supaya keduanya tetap terbaca utuh.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            CategoryBadge(category: transaction.category)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.merchant)
                    .font(.body.weight(.medium))
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                HStack(spacing: 6) {
                    Text(transaction.category).lineLimit(1)
                    if let source = Theme.sourceName(transaction.source) {
                        Text(source)
                            .fontWeight(.medium)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.rule))
                    }
                }
                .font(.caption)
                .foregroundStyle(Theme.fadedInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(Rupiah.format(transaction.spent))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .layoutPriority(1)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Isi struk pertama sebelum ada catatan: cara pakai, bukan halaman kosong.
struct FirstSteps: View {
    private let steps = [
        ("camera.fill", "Makan & Minum", "Foto struk kertas, atau pilih screenshot bukti bayar"),
        ("text.viewfinder", "Belanja Harian", "Struffy membaca toko, tanggal, dan totalnya di iPhone-mu"),
        ("highlighter", "Tagihan", "Kamu cek dulu dan pilih kategorinya, baru disimpan"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            DashedRule()
            HStack(spacing: 18) {
                Mascot(height: 104)
                Text("Belum ada catatan. Foto struk pertamamu.").font(.title3.bold())
            }
            ForEach(steps, id: \.0) { step in
                HStack(spacing: 14) {
                    Image(systemName: step.0)
                        .font(.headline)
                        .foregroundStyle(Theme.color(for: step.1))
                        .frame(width: 44, height: 44)
                        .background(Theme.color(for: step.1).opacity(0.14), in: RoundedRectangle(cornerRadius: 13))
                        .accessibilityHidden(true)
                    Text(step.2).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.bottom, 16)
    }
}
