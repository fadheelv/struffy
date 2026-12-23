import XCTest
@testable import Struffy

@MainActor
final class BarcodeLayoutTests: XCTestCase {
    func testWidthsFollowAmountsAndFillTheRow() {
        let layout = BarcodeLayout(amounts: [100, 300], width: 402, gap: 2)
        XCTAssertEqual(layout.bars.map(\.lowerBound), [0, 102])
        XCTAssertEqual(layout.bars.last!.upperBound, 402, accuracy: 0.01)
    }

    func testTinyAmountsStayVisible() {
        let layout = BarcodeLayout(amounts: [1, 1_000_000], width: 300, gap: 2)
        XCTAssertGreaterThan(layout.bars[0].upperBound - layout.bars[0].lowerBound, 1.9)
        XCTAssertEqual(layout.bars.last!.upperBound, 300, accuracy: 0.01)
    }

    func testFingerAlwaysHitsTheNearestBar() {
        let layout = BarcodeLayout(amounts: [100, 300], width: 402, gap: 2)
        XCTAssertEqual(layout.index(at: 50), 0)
        XCTAssertEqual(layout.index(at: 100.4), 0)
        XCTAssertEqual(layout.index(at: 101.6), 1)
        XCTAssertEqual(layout.index(at: -20), 0)
        XCTAssertEqual(layout.index(at: 900), 1)
    }

    func testEmptyMonthHasNothingToScan() {
        XCTAssertNil(BarcodeLayout(amounts: [], width: 300, gap: 2).index(at: 10))
    }

    func testBarsRunFromOldestToNewestAndNameTheShop() {
        let day = { Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: $0))! }
        let report = MonthReport([
            Transaction(merchant: "Baru", date: day(9), total: 2_000, category: "Lainnya", source: "paperReceipt"),
            Transaction(merchant: "Lama", date: day(2), total: 1_000, category: "Tagihan", source: "paperReceipt"),
        ], month: day(1), today: day(10))
        XCTAssertEqual(report.bars.map(\.title), ["Lama, 2 Desember", "Baru, 9 Desember"])
        XCTAssertEqual(report.bars.map(\.amount), [1_000, 2_000])
    }

    func testCrowdedMonthIsGroupedByCategory() {
        let day = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 2))!
        let many = (0..<41).map { _ in
            Transaction(merchant: "A", date: day, total: 1_000, category: "Tagihan", source: "paperReceipt")
        }
        let report = MonthReport(many, month: day, today: day)
        XCTAssertEqual(report.bars.map(\.title), ["Tagihan"])
        XCTAssertEqual(report.bars.map(\.amount), [41_000])
    }
}
