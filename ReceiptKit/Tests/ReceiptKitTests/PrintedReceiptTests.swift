import XCTest
@testable import ReceiptKit

final class PrintedReceiptTests: XCTestCase {
    private typealias Row = PrintedReceipt.Row

    private func fixture(_ name: String, total: Int) throws -> PrintedReceipt? {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures"))
        return PrintedReceipt(lines: try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n"), total: total)
    }

    func testItemsWithQuantityAndTax() throws {
        let receipt = PrintedReceipt(lines: [
            "WARUNG BU TINI", "Jl. Contoh No. 1", "Nasi ayam 1 22.000", "Es teh 2 10.000", "TOTAL 32.000", "PB1 10% 3.200",
            "GRAND TOTAL 35.200", "Terima kasih",
        ], total: 35_200)
        XCTAssertEqual(receipt?.items, [Row(name: "Nasi ayam", quantity: 1, amount: 22_000), Row(name: "Es teh", quantity: 2, amount: 10_000)])
        XCTAssertEqual(receipt?.extras, [Row(name: "PB1 10%", amount: 3_200)])
    }

    func testUnitPricesAndVouchers() throws {
        let receipt = try XCTUnwrap(fixture("indomaret-02", total: 124_100))
        XCTAssertEqual(Array(receipt.items.prefix(2)), [
            Row(name: "TWISTKO JGNG BKR 145", quantity: 1, amount: 15_900), Row(name: "VOUCHER", amount: -1_000),
        ])
        XCTAssertEqual(receipt.items.last, Row(name: "IDM KTG PLSTK 1W BSR", quantity: 1, amount: 300))
        XCTAssertEqual(receipt.items.count, 14)
    }

    /// Kolom terakhirnya terpotong jadi "8,80", tapi harga satuannya terbaca utuh dan jumlahnya cocok dengan total.
    func testCutOffAmountUsesTheUnitPrice() throws {
        let receipt = try XCTUnwrap(fixture("alfamart-01", total: 59_500))
        XCTAssertEqual(receipt.items.map(\.amount), [8_800, 200, 7_400, 26_800, 16_100])
        XCTAssertEqual(receipt.extras, [Row(name: "SEDEKAH KEMANUSIAAN", amount: 200)])
    }

    func testNamesAcrossTwoLines() throws {
        let after = try XCTUnwrap(fixture("solaria-01", total: 282_000))
        XCTAssertEqual(after.items.map(\.name), [
            "Nasi Goreng Bebek Cabe Ijo", "Nasi Goreng Sapi Cabe Ijo", "Teh Tarik", "Thai Tea",
            "Chicken Cordon Bleu + French Fries Dan Salad",
        ])
        XCTAssertEqual(after.extras.map(\.amount), [25_637, -5])
        let before = try XCTUnwrap(fixture("marugame-01", total: 370_000))
        XCTAssertEqual(before.items.first, Row(name: "Beef Curry Udon", quantity: 2, amount: 138_000))
        XCTAssertEqual(before.items.last, Row(name: "Cold Ocha", quantity: 3, amount: 51_000))
    }

    func testNothingWhenTheItemsDoNotAddUpOrHaveNoName() throws {
        XCTAssertNil(PrintedReceipt(lines: ["Kopi 20.000", "Roti 15.000", "TOTAL 38.000"], total: 38_000))
        XCTAssertNil(PrintedReceipt(lines: ["Kopi 20.000", "TOTAL 20.000"], total: 25_000))
        XCTAssertNil(try fixture("foodcourt-01", total: 100_000))
    }

    /// Jumlah struk uji yang bisa dicetak ulang. Naikkan kalau aturannya membaik.
    func testCoverageOfRealReceipts() throws {
        let totals = ["alfamart-01": 59_500, "bebekcarok-01": 104_000, "dadarberedar-01": 108_900, "dcrepes-01": 70_500,
                      "foodcourt-01": 100_000, "indomaret-01": 7_500, "indomaret-02": 124_100, "kongkow-01": 109_000,
                      "laundry-01": 42_300, "marugame-01": 370_000, "phd-01": 160_001, "solaria-01": 282_000,
                      "solaria-02": 229_000, "uniqlo-01": 200_000, "yogya-01": 263_600]
        let printed = try totals.filter { try fixture($0.key, total: $0.value) != nil }.keys.sorted()
        XCTAssertGreaterThanOrEqual(printed.count, 11, "\(printed)")
    }
}
