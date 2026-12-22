import XCTest
@testable import ReceiptKit

final class LineAssemblerTests: XCTestCase {
    func testSameRowBlocksAreJoinedLeftToRight() {   // Review Focus 6
        // Kolom label dan kolom angka terbaca sebagai blok terpisah, angka sedikit lebih tinggi.
        let boxes = [TextBox(text: "SUBTOTAL", minX: 0.05, minY: 0.500, maxX: 0.3, maxY: 0.520),
                     TextBox(text: "TOTAL",    minX: 0.05, minY: 0.530, maxX: 0.2, maxY: 0.550),
                     TextBox(text: "TUNAI",    minX: 0.05, minY: 0.560, maxX: 0.2, maxY: 0.580),
                     TextBox(text: "10.000",   minX: 0.70, minY: 0.556, maxX: 0.9, maxY: 0.576),
                     TextBox(text: "7.500",    minX: 0.70, minY: 0.496, maxX: 0.9, maxY: 0.516),
                     TextBox(text: "7.500",    minX: 0.70, minY: 0.526, maxX: 0.9, maxY: 0.546)]
        XCTAssertEqual(LineAssembler.lines(from: boxes), ["SUBTOTAL 7.500", "TOTAL 7.500", "TUNAI 10.000"])
    }
    func testSeparateRowsStaySeparate() {
        let boxes = [TextBox(text: "TOTAL", minX: 0.05, minY: 0.50, maxX: 0.2, maxY: 0.52),
                     TextBox(text: "Rp 54.500", minX: 0.05, minY: 0.53, maxX: 0.3, maxY: 0.55)]
        XCTAssertEqual(LineAssembler.lines(from: boxes), ["TOTAL", "Rp 54.500"])
    }
    func testTiltedRowsAreJoinedAlongTheTilt() {
        // Kertas miring: di kanan, tiap baris turun satu baris penuh. Tanpa koreksi, "Total" berpasangan dengan 9.455.
        let slope = 0.05
        func box(_ text: String, row: Int, x: Double, width: Double) -> TextBox {
            let center = 0.5 + Double(row) * 0.035 + slope * (x + width / 2 - 0.5)
            return TextBox(text: text, minX: x, minY: center - 0.01, maxX: x + width, maxY: center + 0.01, slope: slope)
        }
        let boxes = [box("Subtotal", row: 0, x: 0.05, width: 0.2), box("94.545", row: 0, x: 0.75, width: 0.2),
                     box("PB1", row: 1, x: 0.05, width: 0.1), box("9.455", row: 1, x: 0.75, width: 0.2),
                     box("Total", row: 2, x: 0.05, width: 0.15), box("104.000", row: 2, x: 0.75, width: 0.2)]
        XCTAssertEqual(LineAssembler.lines(from: boxes.shuffled()), ["Subtotal 94.545", "PB1 9.455", "Total 104.000"])
    }
    func testCyrillicAndGreekLookalikesBecomeLatin() {
        // Vision kadang membaca huruf Latin sebagai huruf Kiril atau Yunani yang bentuknya sama.
        let boxes = [TextBox(text: "\u{041A}\u{043E}\u{0440}\u{0456} Kenangan", minX: 0, minY: 0.1, maxX: 0.5, maxY: 0.12),
                     TextBox(text: "\u{0422}\u{039F}\u{0422}\u{0410}L 7.500", minX: 0, minY: 0.2, maxX: 0.5, maxY: 0.22)]
        XCTAssertEqual(LineAssembler.lines(from: boxes), ["Kopi Kenangan", "TOTAL 7.500"])
    }
}
