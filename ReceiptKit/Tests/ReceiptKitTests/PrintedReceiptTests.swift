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

    /// Struk Yogya: kode barang di baris sendiri, dan harganya bisa menempel di baris kode atau baris nama.
    func testItemCodesOnTheirOwnLine() throws {
        let scanned = try XCTUnwrap(fixture("yogya-01", total: 263_600))
        XCTAssertEqual(Array(scanned.items.prefix(3)), [
            Row(name: "MOMSRECIPEMANGO 108G", amount: 9_450), Row(name: "MOMSRECIPE STBRY110G", amount: 9_450),
            Row(name: "MOMSRECIPE BBGUM110G", amount: 9_450),
        ])
        XCTAssertEqual(scanned.items.count, 12)
        // Struk yang sama, difoto biasa lalu dipilih dari galeri.
        let photographed = PrintedReceipt(lines: [
            "YOGYA GRAND KARAWANG", "hite /ew.10.wr oe.com", "TEM # 123456789012", "IOMSRECIPEMANGO 108 9.450", "TEM # 1234567890123",
            "MOMSRECIPE BBGUM110G 9.450", "1.0 x 9450", "ITEM # 123456789012", "TROP SLIM CANOLABTLI 86.950",
            "SH1008 RP 76950 1.0 10.000-", "SUBTOTAL 105.850", "TOTAL DISCOUNI 10.000-", "TOTAL 95.850", "DEBIT CARD 95.850",
        ], total: 95_850)
        XCTAssertEqual(photographed?.items, [
            Row(name: "IOMSRECIPEMANGO 108", amount: 9_450), Row(name: "MOMSRECIPE BBGUM110G", amount: 9_450),
            Row(name: "TROP SLIM CANOLABTLI", amount: 86_950), Row(name: "SH1008", amount: -10_000),
        ])
    }

    /// Struk FamilyMart: "TOTAL PAID" di bawah uang tunai mengulang totalnya, dan potongannya di baris sendiri.
    func testRepeatedTotalAndDiscountOnItsOwnLine() {
        for quantity in ["1", "l"] {
            let receipt = PrintedReceipt(lines: [
                "FamilyMart", "STORE : ATI", "18/12/2026 10:58 POS ID : 001", "CASHIER: Siti Aminah", "*SALES RECEIPT*",
                "GuribeeRumputLaut18", "2,000 X 1 2,000", "Aquviva Btl 700ml", "3,500 X \(quantity) 3,500",
                "Bdl Snack/Bev Free CalbeeFF20g", "-2.000", "TOTAL Rp 3,500", "CASH 3,500", "3,500", "TOTAL PAID Rp 3,500",
                "ANDA HEMAT 2,000",
            ], total: 3_500)
            XCTAssertEqual(receipt?.items, [
                Row(name: "GuribeeRumputLaut18", quantity: 1, amount: 2_000), Row(name: "Aquviva Btl 700ml", quantity: 1, amount: 3_500),
                Row(name: "Bdl Snack/Bev Free CalbeeFF20g", amount: -2_000),
            ])
            XCTAssertEqual(receipt?.extras, [])
        }
    }

    /// Di iPhone, nilai pembulatan bisa terbaca di baris sebelum labelnya.
    func testRoundingSplitFromItsLabel() {
        let lines = ["Nasi Goreng 1 51,819", "Thai Tea 3 65,457", "ITEMS: 4 117,276", "Pb1 10% 11,729", "Before Rounding 129,005", "-5", "Rounding", "Total 129,000"]
        XCTAssertEqual(PrintedReceipt(lines: lines, total: 129_000)?.extras, [Row(name: "Pb1 10%", amount: 11_729), Row(name: "Pembulatan", amount: -5)])
        XCTAssertNil(PrintedReceipt(lines: lines.filter { !$0.contains("ounding") }, total: 129_000))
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
        XCTAssertGreaterThanOrEqual(printed.count, 12, "\(printed)")
    }
}
