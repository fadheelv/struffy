import CoreGraphics
import ReceiptKit
import SwiftData
import XCTest
@testable import Struffy

@MainActor
final class SummaryTests: XCTestCase {
    private func transaction(_ category: String, _ total: Int, adminFee: Int? = nil, month: Int = 12, day: Int = 10) -> Transaction {
        Transaction(
            merchant: "Toko", date: Calendar.jakarta.date(from: DateComponents(year: 2026, month: month, day: day))!,
            total: total, adminFee: adminFee, category: category, source: "paperReceipt")
    }

    /// Mengetik atau menghapus di posisi kursor. `|` menandai kursornya.
    private func edit(_ marked: String, _ typed: String, deleting: Int = 0) -> String? {
        let caret = (marked as NSString).range(of: "|").location
        let text = marked.replacingOccurrences(of: "|", with: "")
        let range = NSRange(location: caret - deleting, length: deleting)
        guard let result = Rupiah.edit(text, range: range, with: typed) else { return nil }
        return (result.text as NSString).replacingCharacters(in: NSRange(location: result.caret, length: 0), with: "|")
    }

    func testDotsAppearWhileTyping() {
        var text = "|"
        for (digit, expected) in [("3", "Rp3|"), ("5", "Rp35|"), ("2", "Rp352|"), ("0", "Rp3.520|"), ("0", "Rp35.200|")] {
            text = edit(text, digit) ?? ""
            XCTAssertEqual(text, expected)
        }
    }

    func testCaretStaysInPlaceWhenEditingTheMiddle() {
        XCTAssertEqual(edit("Rp3|5.200", "9"), "Rp39|5.200")
        XCTAssertEqual(edit("Rp35|.200", "9"), "Rp359|.200")
        XCTAssertEqual(edit("Rp|35.200", "1"), "Rp1|35.200")
        XCTAssertEqual(edit("|Rp35.200", "1"), "Rp1|35.200")
    }

    func testDeleting() {
        XCTAssertEqual(edit("Rp35.200|", "", deleting: 1), "Rp3.520|")
        // Titik bukan digit, jadi yang terhapus digit di sebelah kirinya.
        XCTAssertEqual(edit("Rp35.|200", "", deleting: 1), "Rp3|.200")
        XCTAssertEqual(edit("Rp3|", "", deleting: 1), "|")
        XCTAssertEqual(edit("Rp35.200|", "", deleting: 8), "|")
    }

    func testPastedTextAndLimit() {
        XCTAssertEqual(edit("|", "Rp 12.500"), "Rp12.500|")
        XCTAssertNil(edit("Rp123.456.789.012|", "3"))
    }

    func testRupiahFormat() {
        XCTAssertEqual(Rupiah.format(54500), "Rp54.500")
        XCTAssertEqual(Rupiah.format(1_254_000), "Rp1.254.000")
        XCTAssertEqual(Rupiah.format(0), "Rp0")
    }

    func testMonthlySummary() {
        let transactions = [
            transaction("Makan & Minum", 20000), transaction("Makan & Minum", 25000, adminFee: 1000),
            transaction("Transportasi", 50000), transaction("Tagihan", 99000, month: 11, day: 30),
        ]
        let summary = monthlySummary(transactions, month: DateComponents(year: 2026, month: 12))
        XCTAssertEqual(summary.map(\.category), ["Transportasi", "Makan & Minum"])
        XCTAssertEqual(summary.map(\.amount), [50000, 46000])
    }

    func testMonthBoundaryUsesJakartaTime() {
        // 1 Desember 00.00 di Jakarta masih 30 November di UTC.
        let summary = monthlySummary([transaction("Tagihan", 5000, day: 1)], month: DateComponents(year: 2026, month: 12))
        XCTAssertEqual(summary.map(\.amount), [5000])
    }

    func testContainerStoresTransactions() throws {
        // Context tidak menahan container-nya, jadi container harus disimpan selama test.
        let container = try SharedStore.container(inMemory: true)
        let context = container.mainContext
        let saved = transaction("Tagihan", 5000, adminFee: 500)
        saved.ocrLines = ["TOKO", "TOTAL 5.000"]
        context.insert(saved)
        try context.save()
        let fetched = try XCTUnwrap(context.fetch(FetchDescriptor<Transaction>()).first)
        XCTAssertEqual(fetched.spent, 5500)
        XCTAssertEqual(fetched.ocrLines, ["TOKO", "TOTAL 5.000"])
        withExtendedLifetime(container) {}
    }

    func testPhotoIsSavedAsJPEGAndDeleted() throws {
        let canvas = try XCTUnwrap(CGContext(
            data: nil, width: 20, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let filename = try PhotoStore.save(try XCTUnwrap(canvas.makeImage()))
        let data = try Data(contentsOf: PhotoStore.url(for: filename))
        XCTAssertEqual(Array(data.prefix(3)), [0xFF, 0xD8, 0xFF])
        PhotoStore.delete(filename)
        XCTAssertFalse(FileManager.default.fileExists(atPath: PhotoStore.url(for: filename).path))
    }

    func testFallsBackToAppFolderWithoutAppGroup() {
        let group = URL(fileURLWithPath: "/grup")
        XCTAssertEqual(SharedStore.directory(groupURL: group), group)
        XCTAssertEqual(SharedStore.directory(groupURL: nil), URL.applicationSupportDirectory)
    }

    func testCalendarWeeksStartOnMonday() {
        // 1 Desember 2026 hari Selasa.
        let december = MonthReport([], month: transaction("Tagihan", 1).date).weeks
        XCTAssertEqual(december.map { $0.map { $0?.number } }.first, [nil, 1, 2, 3, 4, 5, 6])
        XCTAssertEqual(december.map { $0.map { $0?.number } }.last, [28, 29, 30, 31, nil, nil, nil])
        // 1 November 2026 hari Minggu, jadi minggu pertamanya cuma berisi satu tanggal.
        let november = MonthReport([], month: transaction("Tagihan", 1, month: 11).date).weeks
        XCTAssertEqual(november.first?.compactMap { $0?.number }, [1])
        XCTAssertEqual(november.count, 6)
        XCTAssertEqual(november.flatMap { $0 }.compactMap { $0?.number }, Array(1...30))
    }

    func testCalendarDayRanksItsCategories() {
        let report = MonthReport([
            transaction("Makan & Minum", 20000), transaction("Transportasi", 30000), transaction("Makan & Minum", 15000),
            transaction("Tagihan", 90000, day: 11), transaction("Tagihan", 90000, month: 11),
        ], month: transaction("Tagihan", 1).date)
        let days = report.weeks.flatMap { $0 }.compactMap { $0 }.filter { !$0.transactions.isEmpty }
        XCTAssertEqual(days.map(\.number), [10, 11])
        XCTAssertEqual(days[0].categories, ["Makan & Minum", "Transportasi"])
        XCTAssertEqual(days[0].total, 65000)
        XCTAssertEqual(days.reduce(0) { $0 + $1.total }, report.total)
    }

    func testCategoryTransactionsStartWithTheLargest() {
        let small = transaction("Transportasi", 18_000, day: 20)
        let older = transaction("Transportasi", 50_000, day: 3), newer = transaction("Transportasi", 50_000, day: 9)
        // Biaya admin ikut dihitung, sama seperti jumlah kategorinya.
        let withFee = transaction("Transportasi", 49_500, adminFee: 1_000)
        let others = [transaction("Tagihan", 90_000), transaction("Transportasi", 70_000, month: 11)]
        let report = MonthReport([small, older, newer, withFee] + others, month: small.date)
        XCTAssertEqual(report.transactions(in: "Transportasi").map(\.id), [withFee, newer, older, small].map(\.id))
        XCTAssertTrue(report.transactions(in: "Lainnya").isEmpty)
    }

    func testEveryCategoryHasItsOwnIcon() {
        let icons = Categorizer.all.map(StruffyIcon.init(category:))
        XCTAssertEqual(Set(icons).count, Categorizer.all.count)
        XCTAssertFalse(icons.contains(.category), "Label harga hanya untuk langkah memilih kategori")
    }
}
