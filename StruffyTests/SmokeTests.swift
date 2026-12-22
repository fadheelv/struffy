import XCTest
import ReceiptKit

final class SmokeTests: XCTestCase {
    func testReceiptKitIsLinked() {
        XCTAssertEqual(Calendar.jakarta.timeZone.identifier, "Asia/Jakarta")
    }
}
