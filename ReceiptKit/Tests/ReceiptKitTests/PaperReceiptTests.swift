import XCTest
@testable import ReceiptKit

final class PaperReceiptTests: XCTestCase {
    private func parse(_ text: String) -> ParseOutcome {
        ReceiptParser.parse(
            lines: text.components(separatedBy: "\n"),
            kind: .camera,
            today: Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        )
    }

    let indomaret = """
    INDOMARET JL. MERDEKA 12
    22/12/2026 14:03
    INDOMIE GORENG      3.500
    AQUA 600ML          4.000
    SUBTOTAL            7.500
    TOTAL               7.500
    TUNAI              10.000
    KEMBALI             2.500
    """
    func testConfidentReceipt() {
        XCTAssertEqual(parse(indomaret), .confident(ReceiptFields(
            merchant: "Indomaret Jl. Merdeka 12", date: DateComponents(year: 2026, month: 12, day: 22),
            total: 7500, adminFee: nil, source: .paperReceipt)))
    }
    func testLabelAndAmountOnSeparateLines() {       // Review Focus 1
        guard case .confident(let f) = parse("KOPI KENANGAN\n22/12/2026\nTOTAL\nRp 54.500") else { return XCTFail() }
        XCTAssertEqual(f.total, 54500)
    }
    func testLabelWithoutNumberUsesNextLine() {
        for t in ["TOKO A\n22/12/2026\nTOTAL :\n54.500", "TOKO A\n22/12/2026\nTOTAL BELANJA\nRp 54.500"] {
            guard case .confident(let f) = parse(t) else { return XCTFail(t) }
            XCTAssertEqual(f.total, 54500)
        }
    }
    func testItemCountIsNotTotal() {                 // Review Focus 2
        guard case .confident(let f) = parse("WARUNG BU SRI\n22/12/2026\nTOTAL ITEM 3\nTOTAL QTY 5\nTOTAL 45.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 45000)
    }
    func testTaxLineIsNotTotal() {
        guard case .confident(let f) = parse("TOKO A\n22/12/2026\nTOTAL PPN 4.500\nTOTAL 45.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 45000)
    }
    func testSameValueTwiceIsNotAmbiguous() {        // Review Focus 4
        guard case .confident(let f) = parse("TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 20.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 20000)
    }
    func testTwoDifferentTotalsNeedReview() {
        guard case .needsReview(_, let r) = parse("TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 22.000") else { return XCTFail() }
        XCTAssertEqual(r, [.totalAmbiguous([20000, 22000])])
    }
    func testMissingTotalAndDate() {
        guard case .needsReview(let f, let r) = parse("TOKO A\nterima kasih") else { return XCTFail() }
        XCTAssertNil(f.total); XCTAssertEqual(r, [.totalMissing, .dateMissing])
    }
    func testFutureDate() {
        guard case .needsReview(_, let r) = parse("TOKO A\n23/12/2026\nTOTAL 5.000") else { return XCTFail() }
        XCTAssertEqual(r, [.dateInFuture])
    }
    func testEmptyMerchant() {
        guard case .confident(let f) = parse("12345\n22/12/2026\nTOTAL 5.000") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Tanpa nama")
    }
    func testDateWithMonthNameIsNotMerchant() {
        guard case .confident(let f) = parse("22 Des 2026\nTOKO A\nTOTAL 5.000") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Toko A")
    }
    func testDateBelowTotalLabelIsNotAmount() {
        guard case .needsReview(let f, let r) = parse("TOKO A\nTOTAL\n22.12.2026") else { return XCTFail() }
        XCTAssertNil(f.total); XCTAssertEqual(r, [.totalMissing])
    }
    // Pola di bawah ini muncul di struk asli.
    func testTotalReadWithStrayCharacters() {
        for line in ["Tota l 109.000", "GRAND TOTALÙ Rp 109, 000", "T0TAL 109.000"] {
            guard case .confident(let f) = parse("TOKO A\n22/12/2026\n\(line)") else { XCTFail(line); continue }
            XCTAssertEqual(f.total, 109000)
        }
    }
    func testPartialTotalsAreNotTotal() {
        guard case .confident(let f) = parse("TOKO A\n22/12/2026\nSUB-TOTAL 60.000\nTotal Food 40.000\nTotal Beverage 20.000\nTOTAL DISCOUNI 10.000-\nTOTAL 50.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 50000)
    }
    func testImplausiblySmallTotalNeedsReview() {
        for line in ["TOTAL 2 BCA", "TOTAL 140,91"] {
            guard case .needsReview(let f, let r) = parse("TOKO A\n22/12/2026\n\(line)") else { XCTFail(line); continue }
            XCTAssertNil(f.total); XCTAssertEqual(r, [.totalMissing])
        }
    }
    func testMerchantIsOnlyTakenFromHeader() {
        guard case .confident(let f) = parse("Bon CA80-135 Kasir : ANI\nTEH BOTOL 1 5,000 5,000\nTOTAL 5.000\n22/12/2026\nKRITIK DAN SARAN") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Tanpa nama")
    }
    func testAddressAndMetadataAreNotMerchant() {
        guard case .confident(let f) = parse("NPWP: 001.337.994\nJl. Merdeka 12\nNo. meja: 16\nTOKO A\n22/12/2026\nTOTAL 5.000") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Toko A")
    }
    func testItemCountBeforeLabelIsIgnored() {
        guard case .confident(let f) = parse("TOKO A\n22/12/2026\n12 items Grand Total : 370.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 370000)
    }
    func testLargerAmountBelowTotalNeedsReview() {
        // "Subtotal" yang terpotong jadi "total", atau total sebelum pajak.
        guard case .needsReview(let f, let r) = parse("TOKO A\n22/12/2026\ntotal Rp 94.545\nPB1 Rp 9.455\nRp 104.000\nBANK Rp 104.000") else { return XCTFail() }
        XCTAssertNil(f.total); XCTAssertEqual(r, [.totalAmbiguous([94545, 104000])])
    }
    func testCashBelowTotalIsNotSuspicious() {
        guard case .confident(let f) = parse("TOKO A\n22/12/2026\nTOTAL 94.545\nTUNAI 100.000\nKEMBALI 5.455\nTELP 1500280") else { return XCTFail() }
        XCTAssertEqual(f.total, 94545)
    }
    func testStrayMarksAroundMerchantAreTrimmed() {
        guard case .confident(let f) = parse("* TOKO A»\n22/12/2026\nTOTAL 5.000") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Toko A")
    }
    func testCutOffItemPriceStillEndsHeader() {
        guard case .confident(let f) = parse("Bon CA80-135\nTEH BOTOL 1 5,000 5,00\nTOTAL 5.000\n22/12/2026") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Tanpa nama")
    }
    func testTopUpSlipIsRejected() {
        XCTAssertEqual(parse("PT.SUMBER ALFARIA TRIJAYA\n.: TOPUP DANA (BI SNAP) :.\n22/12/2026\nTOTAL PEMBAYARAN : Rp.500.000.-"), .rejected(.incomingMoney))
        XCTAssertEqual(parse("INDOMARET\nTOP UP GOPAY\n22/12/2026\nTOTAL 100.000"), .rejected(.incomingMoney))
    }
    func testPurchasesMentioningTopUpAreKept() {
        for text in ["TOKO A\n22/12/2026\nTOPUP PULSA 50.000\nTOTAL 52.000",             // pulsa itu pengeluaran
                     "TOKO A\n22/12/2026\nROTI 2.000\nTOPUP GOPAY 50.000\nTOTAL 52.000",  // bercampur dengan belanjaan
                     "TOKO A\n22/12/2026\nTOTAL 52.000\nTOP UP GOPAY GRATIS ADMIN"] {     // iklan di kaki struk
            guard case .confident(let f) = parse(text) else { XCTFail(text); continue }
            XCTAssertEqual(f.total, 52000)
        }
    }
}
