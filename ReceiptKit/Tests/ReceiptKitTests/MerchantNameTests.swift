import XCTest
@testable import ReceiptKit

final class MerchantNameTests: XCTestCase {
    func testCapsBecomeTitleCase() {
        XCTAssertEqual(MerchantName.tidy("WARUNG BU TINI"), "Warung Bu Tini")
        XCTAssertEqual(MerchantName.tidy("INDOMARET JL. MERDEKA 12"), "Indomaret Jl. Merdeka 12")
        XCTAssertEqual(MerchantName.tidy("7-ELEVEN"), "7-Eleven")
        XCTAssertEqual(MerchantName.tidy("D'CREPES"), "D'Crepes")
        XCTAssertEqual(MerchantName.tidy("MCDONALD'S"), "Mcdonald's")
    }

    func testAbbreviationsStayInCaps() {
        for name in ["PHD", "KFC", "H&M", "IKEA"] { XCTAssertEqual(MerchantName.tidy(name), name) }
        XCTAssertEqual(MerchantName.tidy("PT SUMBER ALFARIA"), "PT Sumber Alfaria")
        XCTAssertEqual(MerchantName.tidy("SPBU PERTAMINA"), "SPBU Pertamina")
    }

    func testMixedCaseIsKept() {
        for name in ["Kopi Kenangan", "McDonald's", "kopi tuku", "Tanpa nama", ""] { XCTAssertEqual(MerchantName.tidy(name), name) }
    }
}
