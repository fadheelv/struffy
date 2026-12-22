import XCTest
@testable import Struffy

@MainActor
final class MonthReportTests: XCTestCase {
    private func day(_ day: Int, month: Int = 12) -> Date {
        Calendar.jakarta.date(from: DateComponents(year: 2026, month: month, day: day))!
    }

    private func transaction(_ merchant: String, _ total: Int, _ date: Date, category: String = "Lainnya") -> Transaction {
        Transaction(merchant: merchant, date: date, total: total, category: category, source: "paperReceipt")
    }

    func testAverageUsesOnlyDaysThatHavePassedThisMonth() {
        let report = MonthReport([transaction("A", 100_000, day(1))], month: day(1), today: day(10))
        XCTAssertEqual(report.averagePerDay, 10_000)
    }

    func testAverageUsesWholeMonthForPastMonths() {
        let report = MonthReport([transaction("A", 300_000, day(5, month: 11))], month: day(1, month: 11), today: day(10))
        XCTAssertEqual(report.averagePerDay, 10_000)
    }

    func testBiggestAndMostVisited() {
        let report = MonthReport([
            transaction("Kopi Kenangan", 25_000, day(2)), transaction("kopi  kenangan", 20_000, day(3)),
            transaction("Uniqlo", 299_000, day(4)), transaction("Lama", 900_000, day(4, month: 11)),
        ], month: day(1), today: day(10))
        XCTAssertEqual(report.total, 344_000)
        XCTAssertEqual(report.biggest?.merchant, "Uniqlo")
        XCTAssertEqual(report.mostVisited?.merchant, "Kopi Kenangan")
        XCTAssertEqual(report.mostVisited?.count, 2)
    }

    func testMostVisitedNeedsTwoVisitsAndANamedMerchant() {
        let report = MonthReport([
            transaction("Uniqlo", 1_000, day(2)),
            transaction(ReceiptDraft.unnamedMerchant, 1_000, day(3)), transaction(ReceiptDraft.unnamedMerchant, 1_000, day(4)),
        ], month: day(1), today: day(10))
        XCTAssertNil(report.mostVisited)
    }

    func testHistoryStartsWithCurrentMonthAndSkipsEmptyMonths() {
        let history = MonthReport.history([transaction("A", 1_000, day(5, month: 9))], today: day(10))
        XCTAssertEqual(history.map(\.month), [day(1), day(1, month: 9)])
        XCTAssertEqual(history.map(\.total), [0, 1_000])
    }
}
