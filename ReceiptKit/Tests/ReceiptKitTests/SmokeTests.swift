import XCTest
@testable import ReceiptKit

final class SmokeTests: XCTestCase {
    func testCalendarIsJakarta() {
        XCTAssertEqual(Calendar.jakarta.timeZone.identifier, "Asia/Jakarta")
    }
}
