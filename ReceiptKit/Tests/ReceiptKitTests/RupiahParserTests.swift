import XCTest
@testable import ReceiptKit

final class RupiahParserTests: XCTestCase {
    func testFormats() {
        XCTAssertEqual(RupiahParser.parse("54.500"), 54500)
        XCTAssertEqual(RupiahParser.parse("54,500"), 54500)
        XCTAssertEqual(RupiahParser.parse("Rp 54.500"), 54500)
        XCTAssertEqual(RupiahParser.parse("Rp54.500"), 54500)
        XCTAssertEqual(RupiahParser.parse("TOTAL : 1.254.000"), 1254000)
        XCTAssertEqual(RupiahParser.parse("8000"), 8000)
    }
    func testDecimalSuffixIsDropped() {              // Review Focus 3
        XCTAssertEqual(RupiahParser.parse("54.500,00"), 54500)
        XCTAssertEqual(RupiahParser.parse("Rp54,500.00"), 54500)
    }
    func testNoNumber() { XCTAssertNil(RupiahParser.parse("TOTAL")) }
    func testAmountOnly() {
        XCTAssertTrue(RupiahParser.isAmountOnly(" Rp 54.500 "))
        XCTAssertTrue(RupiahParser.isAmountOnly("54.500,00"))
        XCTAssertFalse(RupiahParser.isAmountOnly("TUNAI 10.000"))
    }
    // Pola di bawah ini muncul di struk asli.
    func testSpaceAfterSeparatorIsJoined() {
        XCTAssertEqual(RupiahParser.parse("Rp 160, 001"), 160001)
        XCTAssertEqual(RupiahParser.parse("109. 000"), 109000)
        XCTAssertTrue(RupiahParser.isAmountOnly("109. 000"))
    }
    func testTrailingDash() {
        XCTAssertEqual(RupiahParser.parse("Rp.500.000.-"), 500000)
        XCTAssertEqual(RupiahParser.parse("Rp500.000,-"), 500000)
    }
    func testCutOffAmountIsNotGuessed() {
        XCTAssertNil(RupiahParser.parse("Total Belanja 59,"))
        XCTAssertNil(RupiahParser.parse("1.254.00"))    // digit terakhir hilang, bukan desimal
        XCTAssertNil(RupiahParser.parse("264.5000"))
    }
}
