import XCTest
@testable import ReceiptKit

final class ReceiptDateParserTests: XCTestCase {
    func testNumericFormats() {
        XCTAssertEqual(ReceiptDateParser.parse("22/12/2026 14:03"), DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(ReceiptDateParser.parse("22-12-2026"), DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(ReceiptDateParser.parse("22.12.2026"), DateComponents(year: 2026, month: 12, day: 22))
    }
    func testShortYearAndMonthNames() {              // Review Focus 5
        XCTAssertEqual(ReceiptDateParser.parse("22/12/26"), DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(ReceiptDateParser.parse("22 Des 2026, 14:03"), DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(ReceiptDateParser.parse("22 Dec 2026"), DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(ReceiptDateParser.parse("3 Agustus 2026"), DateComponents(year: 2026, month: 8, day: 3))
    }
    func testInvalidDate() { XCTAssertNil(ReceiptDateParser.parse("31/02/2026")) }
    func testFuture() {
        let today = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        XCTAssertTrue(ReceiptDateParser.isFuture(DateComponents(year: 2026, month: 12, day: 23), today: today))
        XCTAssertFalse(ReceiptDateParser.isFuture(DateComponents(year: 2026, month: 12, day: 22), today: today))
    }
    func testTimeIsNotReadAsYear() {
        XCTAssertNil(ReceiptDateParser.parse("22 Des 14:03"))
    }
}
