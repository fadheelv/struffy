import XCTest
@testable import ReceiptKit

final class PaymentScreenshotTests: XCTestCase {
    private func parse(_ text: String) -> ParseOutcome {
        ReceiptParser.parse(
            lines: text.components(separatedBy: "\n"),
            kind: .screenshot,
            today: Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        )
    }

    func testGoPayWithAdminFee() {
        let s = "GoPay\nPembayaran berhasil\n22 Des 2026, 14:03\nMerchant\nKopi Kenangan Sudirman\nNominal\nRp25.000\nBiaya admin\nRp1.000\nTotal bayar\nRp26.000"
        XCTAssertEqual(parse(s), .confident(ReceiptFields(merchant: "Kopi Kenangan Sudirman",
            date: DateComponents(year: 2026, month: 12, day: 22), total: 25000, adminFee: 1000, source: .gopay)))
    }
    func testTotalBayarOnlyMinusAdmin() {
        guard case .confident(let f) = parse("DANA\n22/12/2026\nPenerima: Toko Budi\nBiaya layanan Rp500\nTotal bayar Rp10.500") else { return XCTFail() }
        XCTAssertEqual(f.total, 10000); XCTAssertEqual(f.adminFee, 500); XCTAssertEqual(f.merchant, "Toko Budi")
    }
    func testDiscountUsesAmountPaid() {             // Review Focus 7
        guard case .confident(let f) = parse("ShopeePay\n22/12/2026\nMerchant: Bakso Pak Kumis\nNominal Rp25.000\nDiskon -Rp5.000\nTotal bayar Rp20.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 20000); XCTAssertNil(f.adminFee)
    }
    func testTotalDiscountLineIsNotAmountPaid() {
        guard case .confident(let f) = parse("GoPay\n22/12/2026\nMerchant: Toko A\nTotal diskon Rp5.000\nTotal bayar Rp20.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 20000)
    }
    func testNominalOnly() {
        guard case .confident(let f) = parse("OVO\n22/12/2026\nMerchant: Warung Sate\nNominal Rp30.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 30000)
    }
    func testSumberDanaIsNotDana() {
        guard case .confident(let f) = parse("BCA\nTransfer berhasil\n22/12/2026\nSumber dana\nTabungan\nTujuan\nToko Budi\nJumlah Rp50.000") else { return XCTFail() }
        XCTAssertEqual(f.source, .bank); XCTAssertEqual(f.merchant, "Toko Budi")
    }
    func testIncomingIsRejected() {
        XCTAssertEqual(parse("OVO\nTop Up berhasil\n22/12/2026\nNominal Rp100.000"), .rejected(.incomingMoney))
        XCTAssertEqual(parse("BCA\nTransfer masuk\n22/12/2026\nJumlah Rp50.000"), .rejected(.incomingMoney))
    }
    func testUnknownSourceFallsBackAndNeedsReview() {
        guard case .needsReview(let f, let r) = parse("Aplikasi X\n22/12/2026\nTOTAL 15.000") else { return XCTFail() }
        XCTAssertEqual(f.total, 15000); XCTAssertEqual(f.source, .unknownScreenshot)
        XCTAssertEqual(r, [.unknownScreenshotSource])
    }
    func testRecipientInsideSentence() {
        func merchant(_ sentence: String) -> String? {
            guard case .confident(let f) = parse("DANA\n12 Sep 2026 • 12:22\n\(sentence)\nTotal Payment Rp16.000\nPayment Method DANA Balance") else { return nil }
            return f.merchant
        }
        XCTAssertEqual(merchant("Send Money Rp16.000 to ANDIKA BUDI\nSANTOSO - Seabank Indonesia •••• 0000"), "Andika Budi Santoso")
        XCTAssertEqual(merchant("Payment to Yayasan Contoh Baik"), "Yayasan Contoh Baik")
        XCTAssertEqual(merchant("Ditransfer ke B*** S***\nGoPay ****0000"), "B*** S***")
        // Titik samarannya dibaca berbeda-beda, tapi orangnya sama.
        XCTAssertEqual(merchant("Send Money Rp16.000 to Ani S• •i Le....i -\n081200000000"), "Ani S•••i Le•••i")
        XCTAssertEqual(merchant("Send Money Rp16.000 to Ani S••i Le•••••i -\n081200000000"), "Ani S•••i Le•••i")
    }
    func testWalletAccountAsksBeforeSaving() {
        guard case .needsReview(let f, let r) = parse("DANA\n21 Dec 2026\nPayment to GoPay VA • ••0000 - Bxxxxxxx\nTotal Payment Rp80.999\nPayment Method DANA Balance") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "GoPay VA"); XCTAssertEqual(f.source, .dana); XCTAssertEqual(f.total, 80999)
        XCTAssertEqual(r, [.possibleTopUp])
    }
    func testPromoIsNotRecipient() {
        guard case .confident(let f) = parse("GoPay\n22/12/2026\nTotal Rp16.844\nTransfer GoPay ke GoPay, bisa dapet s.d. 50rb.") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Tanpa nama")
    }
    func testLabelAndValueJoinedWithoutColon() {    // LineAssembler menggabung kolom dengan spasi
        guard case .confident(let f) = parse("GoPay\n22/12/2026\nMerchant ID 12345\nMerchant Kopi Kenangan\nBiaya admin Rp1.000\nTotal bayar Rp26.000") else { return XCTFail() }
        XCTAssertEqual(f.merchant, "Kopi Kenangan"); XCTAssertEqual(f.total, 25000)
    }
}
