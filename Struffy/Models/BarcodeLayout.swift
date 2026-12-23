import CoreGraphics

/// Posisi batang di kode batang belanja. Dipakai untuk menggambar dan untuk mencari batang di bawah jari,
/// jadi yang disorot selalu sama dengan yang terlihat.
struct BarcodeLayout {
    let bars: [ClosedRange<CGFloat>]

    init(amounts: [Int], width: CGFloat, gap: CGFloat, minimum: CGFloat = 2) {
        guard !amounts.isEmpty else {
            bars = []
            return
        }
        let available = max(width - gap * CGFloat(amounts.count - 1), 1)
        let total = CGFloat(max(amounts.reduce(0, +), 1))
        // Nominal kecil tetap digambar minimal 2 poin, lalu semuanya dirapatkan supaya pas selebar kertas.
        let widths = amounts.map { max(available * CGFloat($0) / total, minimum) }
        let scale = available / widths.reduce(0, +)
        var x: CGFloat = 0
        bars = widths.map { width in
            defer { x += width * scale + gap }
            return x...(x + width * scale)
        }
    }

    /// Batang terdekat dari jari, termasuk saat jarinya di celah atau di luar tepi.
    func index(at x: CGFloat) -> Int? {
        bars.indices.min { distance(from: x, to: bars[$0]) < distance(from: x, to: bars[$1]) }
    }

    private func distance(from x: CGFloat, to bar: ClosedRange<CGFloat>) -> CGFloat {
        max(bar.lowerBound - x, x - bar.upperBound, 0)
    }
}
