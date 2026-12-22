import ReceiptKit
import SwiftUI

struct CategoryBadge: View {
    let category: String
    @ScaledMetric private var size: CGFloat = 38

    var body: some View {
        Image(systemName: Theme.icon(for: category))
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(Theme.color(for: category))
            .frame(width: size, height: size)
            .background(Theme.color(for: category).opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.3))
            .accessibilityHidden(true)
    }
}

/// Kode batang belanja: satu batang per transaksi, dari awal sampai akhir bulan.
/// Lebarnya sebanding dengan nominal dan warnanya menunjukkan kategori, jadi bentuknya berbeda setiap bulan.
struct SpendingBarcode: View {
    let report: MonthReport
    var height: CGFloat = 52
    private let gap: CGFloat = 2

    private var bars: [(category: String, amount: Int)] {
        // Lebih dari 40 batang jadi terlalu tipis untuk dilihat, jadi digabung per kategori.
        guard report.transactions.count <= 40 else { return report.categories.map { ($0.name, $0.amount) } }
        return report.transactions.reversed().map { ($0.category, $0.spent) }
    }

    var body: some View {
        Canvas { context, size in
            let bars = bars
            guard !bars.isEmpty else { return }
            let available = size.width - gap * CGFloat(bars.count - 1)
            let widths = bars.map { max(available * CGFloat($0.amount) / CGFloat(max(report.total, 1)), 2) }
            let scale = available / widths.reduce(0, +)
            var x: CGFloat = 0
            for (bar, width) in zip(bars, widths) {
                let rect = CGRect(x: x, y: 0, width: width * scale, height: size.height)
                context.fill(Path(rect), with: .color(Theme.color(for: bar.category)))
                x += width * scale + gap
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Kode batang abu-abu untuk bulan yang belum punya catatan. Polanya tetap, jadi tidak terbaca sebagai data.
struct BlankBarcode: View {
    private let widths: [CGFloat] = [3, 1, 2, 5, 1, 3, 2, 1, 4, 2, 1, 3, 1, 5, 2, 1, 2, 4, 1, 3]

    var body: some View {
        Canvas { context, size in
            let unit = size.width / (widths.reduce(0, +) + CGFloat(widths.count - 1))
            var x: CGFloat = 0
            for width in widths {
                context.fill(Path(CGRect(x: x, y: 0, width: width * unit, height: size.height)), with: .color(Theme.rule.opacity(0.55)))
                x += (width + 1) * unit
            }
        }
        .frame(height: 56)
        .accessibilityHidden(true)
    }
}

/// Isian yang turun ke baris berikutnya kalau tidak muat.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            for item in row.items {
                subviews[item.index].place(
                    at: CGPoint(x: bounds.minX + item.x, y: bounds.minY + row.y + row.height / 2), anchor: .leading,
                    proposal: ProposedViewSize(item.size))
            }
        }
    }

    private struct Row {
        var items: [(index: Int, x: CGFloat, size: CGSize)] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if let last = rows.last, !last.items.isEmpty, last.width + spacing + size.width > width {
                rows.append(Row(y: last.y + last.height + spacing))
            }
            let x = rows[rows.count - 1].items.isEmpty ? 0 : rows[rows.count - 1].width + spacing
            rows[rows.count - 1].items.append((index, x, size))
            rows[rows.count - 1].width = x + size.width
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}
