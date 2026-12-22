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
}
