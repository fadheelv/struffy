import XCTest
@testable import ReceiptKit

final class CategorizerTests: XCTestCase {
    func testKeywords() {
        let c = Categorizer(memory: [:])
        XCTAssertEqual(c.category(for: "INDOMARET JL. MERDEKA"), "Belanja Harian")
        XCTAssertEqual(c.category(for: "Kopi Kenangan"), "Makan & Minum")
        XCTAssertEqual(c.category(for: "SPBU PERTAMINA 34.123"), "Transportasi")
        XCTAssertEqual(c.category(for: "PLN Prabayar"), "Tagihan")
        XCTAssertEqual(c.category(for: "Toko Budi"), "Lainnya")
        XCTAssertEqual(c.category(for: "Apotek Tolong"), "Lainnya")   // "tol" harus kata utuh
    }
    func testGoodsAreNotGroceries() {
        let c = Categorizer(memory: [:])
        for merchant in ["UNIQLO GRAND INDONESIA", "Miniso Dago", "ACE HARDWARE", "AZKO Bandung", "MR. D.I.Y. Cimahi", "H&M", "Gramedia Merdeka"] {
            XCTAssertEqual(c.category(for: merchant), "Belanja Barang", merchant)
        }
        XCTAssertEqual(c.category(for: "Warung Matahari"), "Makan & Minum")
        XCTAssertEqual(c.category(for: "Toko Informasi"), "Lainnya")   // "informa" harus kata utuh
        XCTAssertEqual(Categorizer.all.last, "Lainnya")
    }
    func testMemoryWins() {
        let c = Categorizer(memory: [Categorizer.key(for: "Toko Budi"): "Belanja Harian"])
        XCTAssertEqual(c.category(for: "  TOKO BUDI "), "Belanja Harian")
    }
    func testDuplicate() {
        let a = ReceiptFields(merchant: "Toko A", date: DateComponents(year: 2026, month: 12, day: 22), total: 5000, adminFee: nil, source: .paperReceipt)
        var b = a; b.merchant = "TOKO A "
        XCTAssertTrue(DuplicateCheck.isDuplicate(b, among: [a]))
        b.total = 6000
        XCTAssertFalse(DuplicateCheck.isDuplicate(b, among: [a]))
    }
}
