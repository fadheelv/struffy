import ReceiptKit
import SwiftUI

struct CategoryBadge: View {
    let category: String
    var size: CGFloat = 40

    var body: some View {
        IconStub(icon: StruffyIcon(category: category), color: Theme.color(for: category), size: size)
    }
}

/// Gambar kode batangnya saja, dipakai juga oleh widget.
struct BarcodeBars: View {
    let bars: [MonthReport.Bar]
    /// Batang yang disorot. Batang lain memudar.
    var highlighted: Int?

    static func layout(_ bars: [MonthReport.Bar], width: CGFloat) -> BarcodeLayout {
        BarcodeLayout(amounts: bars.map(\.amount), width: width, gap: 2)
    }

    var body: some View {
        Canvas { context, size in
            for (index, bar) in Self.layout(bars, width: size.width).bars.enumerated() {
                context.opacity = highlighted == nil || highlighted == index ? 1 : 0.28
                let rect = CGRect(x: bar.lowerBound, y: 0, width: bar.upperBound - bar.lowerBound, height: size.height)
                context.fill(Path(rect), with: .color(Theme.color(for: bars[index].category)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Kode batang belanja: satu batang per transaksi, dari awal sampai akhir bulan.
/// Lebarnya sebanding dengan nominal dan warnanya menunjukkan kategori, jadi bentuknya berbeda setiap bulan.
/// Tahan lalu geser untuk memindai. Transaksi di bawah sinar dilaporkan lewat `scanned`.
struct SpendingBarcode: View {
    let bars: [MonthReport.Bar]
    var height: CGFloat = 52
    @Binding var scanned: Int?
    /// Berubah setiap kali sinarnya perlu menyapu sekali, misalnya setelah struk selesai dicetak.
    var sweep = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var laserX: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let layout = BarcodeBars.layout(bars, width: proxy.size.width)
            BarcodeBars(bars: bars, highlighted: scanned)
            .overlay(alignment: .leading) {
                if let laserX { Laser().offset(x: laserX - Laser.width / 2) }
            }
            .overlay {
                HoldAndDrag { x in
                    laserX = x.map { min(max($0, 0), proxy.size.width) }
                    scanned = x.flatMap(layout.index)
                }
                .padding(.vertical, -8)
            }
            .onChange(of: sweep) {
                guard !reduceMotion, laserX == nil else { return }
                laserX = 0
                withAnimation(.easeInOut(duration: 0.75)) {
                    laserX = proxy.size.width
                } completion: {
                    if scanned == nil { laserX = nil }
                }
            }
        }
        .frame(height: height)
        .sensoryFeedback(.selection, trigger: scanned) { _, new in new != nil }
        .accessibilityHidden(true)
    }
}

/// Tahan lalu geser. Melaporkan posisi x jari, lalu `nil` saat diangkat atau dibatalkan.
/// Memakai UIKit karena gesture SwiftUI di iOS 17 menahan guliran layar yang dimulai dari atas view ini.
private struct HoldAndDrag: UIViewRepresentable {
    let onChange: (CGFloat?) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.update))
        hold.minimumPressDuration = 0.15
        view.addGestureRecognizer(hold)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { context.coordinator.onChange = onChange }
    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    @MainActor final class Coordinator: NSObject {
        var onChange: (CGFloat?) -> Void
        init(onChange: @escaping (CGFloat?) -> Void) { self.onChange = onChange }

        @objc func update(_ gesture: UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began, .changed: onChange(gesture.location(in: gesture.view).x)
            default: onChange(nil)
            }
        }
    }
}

private struct Laser: View {
    static let width: CGFloat = 26

    var body: some View {
        ZStack {
            LinearGradient(colors: [.clear, Theme.laser.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing)
            Capsule().fill(Theme.laser).frame(width: 2.5).shadow(color: Theme.laser, radius: 4)
        }
        .frame(width: Self.width)
        .padding(.vertical, -7)
        .allowsHitTesting(false)
    }
}

/// Kode batang abu-abu untuk bulan yang belum punya catatan. Polanya tetap, jadi tidak terbaca sebagai data.
struct BlankBarcode: View {
    var height: CGFloat = 56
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
        .frame(height: height)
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
