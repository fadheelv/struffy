import CoreGraphics
import ReceiptKit
import ReceiptOCR
import SwiftData
import XCTest
@testable import Struffy

/// Memberi teks berbeda untuk tiap halaman, sesuai urutan dibaca.
private final class PageRecognizer: TextRecognizing, @unchecked Sendable {
    private var texts: [String]
    init(_ texts: [String]) { self.texts = texts }
    func lines(in image: CGImage) async throws -> [String] { texts.removeFirst().split(separator: "\n").map(String.init) }
}

private struct FixedRecognizer: TextRecognizing {
    var text: String
    func lines(in image: CGImage) async throws -> [String] { text.split(separator: "\n").map(String.init) }
}

@MainActor
final class CaptureModelTests: XCTestCase {
    private var container: ModelContainer!
    private var image: CGImage!
    private var drafts: PendingStore!
    private let today = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 15))!
    private let receipt = "TOKO A\n22/12/2026\nTOTAL 7.500"
    private let ambiguous = "TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 22.000"

    override func setUp() async throws {
        container = try SharedStore.container(inMemory: true)
        drafts = PendingStore(folder: .temporaryDirectory.appendingPathComponent(UUID().uuidString))
        image = CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
    }

    override func tearDown() async throws {
        try stored().compactMap(\.photoFilename).forEach(PhotoStore.delete)
        drafts.all().map(\.photoFilename).forEach(PhotoStore.delete)
        try? FileManager.default.removeItem(at: drafts.folder)
        container = nil
    }

    private func model(_ text: String) -> CaptureModel {
        let today = today
        return CaptureModel(coordinator: CaptureCoordinator(
            context: container.mainContext, recognizer: FixedRecognizer(text: text), today: { today }), drafts: drafts)
    }
    private func model(pages: [String]) -> CaptureModel {
        let today = today
        return CaptureModel(coordinator: CaptureCoordinator(
            context: container.mainContext, recognizer: PageRecognizer(pages), today: { today }), drafts: drafts)
    }
    /// Menekan Simpan di Cek hasil, dengan total diisi kalau belum terbaca.
    private func accept(_ model: CaptureModel, total: Int? = nil) throws {
        let pending = try XCTUnwrap(model.review)
        var draft = ReceiptDraft(fields: pending.fields, category: pending.category)
        if let total { draft.total = total }
        XCTAssertEqual(try model.finishReview(draft), .saved)
    }
    private func stored() throws -> [Transaction] { try container.mainContext.fetch(FetchDescriptor<Transaction>()) }
    private func remembered() throws -> [String: String] {
        try container.mainContext.fetch(FetchDescriptor<MerchantCategory>())
            .reduce(into: [:]) { $0[$1.merchantKey] = $1.category }
    }
    private func photoExists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: PhotoStore.url(for: name).path) }

    func testClearReceiptIsCheckedBeforeSaving() async throws {
        let model = model(receipt)
        await model.capture(image, kind: .camera)
        let pending = try XCTUnwrap(model.review)
        XCTAssertEqual(pending.fields.total, 7500)
        XCTAssertEqual(pending.reasons, [])
        XCTAssertNil(model.toast)
        XCTAssertEqual(try stored().count, 0)
        XCTAssertFalse(model.isReading)

        try accept(model)
        XCTAssertEqual(model.toast?.total, 7500)
        XCTAssertNil(model.batch)
        XCTAssertFalse(model.isBusy)
    }

    func testReviewIsSavedWithCorrections() async throws {
        let model = model(ambiguous)
        await model.capture(image, kind: .camera)
        let pending = try XCTUnwrap(model.review)
        var draft = ReceiptDraft(fields: pending.fields, category: pending.category)
        XCTAssertEqual(draft.problem(today: today), "Isi total dulu")
        XCTAssertThrowsError(try model.finishReview(draft))
        XCTAssertEqual(try stored().count, 0)

        draft.total = 22000
        draft.category = "Belanja Harian"
        XCTAssertEqual(try model.finishReview(draft), .saved)
        XCTAssertNil(model.review)
        XCTAssertEqual(try stored().map(\.total), [22000])
        XCTAssertEqual(try remembered(), ["toko a": "Belanja Harian"])
    }

    func testUnchangedCategoryIsNotRemembered() async throws {
        let model = model(ambiguous)
        await model.capture(image, kind: .camera)
        let pending = try XCTUnwrap(model.review)
        var draft = ReceiptDraft(fields: pending.fields, category: pending.category)
        draft.total = 22000
        _ = try model.finishReview(draft)
        XCTAssertEqual(try remembered(), [:])
    }

    func testReviewWarnsAboutDuplicateBeforeSaving() async throws {
        let first = model(receipt)
        await first.capture(image, kind: .camera)
        try accept(first)
        let model = model(ambiguous)
        await model.capture(image, kind: .camera)
        var draft = ReceiptDraft(fields: try XCTUnwrap(model.review).fields, category: "Lainnya")
        draft.total = 7500
        XCTAssertEqual(try model.finishReview(draft), .duplicate)
        XCTAssertEqual(try stored().count, 1)
        XCTAssertEqual(try model.finishReview(draft, allowDuplicate: true), .saved)
        XCTAssertEqual(try stored().count, 2)
    }

    func testCancelDeletesPhoto() async throws {
        let model = model(ambiguous)
        await model.capture(image, kind: .camera)
        let photo = try XCTUnwrap(model.review).photoFilename
        XCTAssertTrue(photoExists(photo))
        model.cancelReview()
        XCTAssertFalse(photoExists(photo))
        XCTAssertNil(model.review)
    }

    func testDuplicateIsMarkedInReview() async throws {
        let model = model(receipt)
        await model.capture(image, kind: .camera)
        XCTAssertEqual(model.review?.isDuplicate, false)
        try accept(model)
        await model.capture(image, kind: .camera)
        XCTAssertEqual(model.review?.isDuplicate, true)
        XCTAssertEqual(try stored().count, 1)
    }

    func testUncheckedReceiptsSurviveRestart() async throws {
        let first = model(pages: [receipt, "TOKO B\n22/12/2026\nTOTAL 9.000"])
        first.scan([{ self.image }, { self.image }])
        await first.readPages()

        let model = model(receipt)
        model.openSharedDraft()
        XCTAssertEqual(model.review?.fields.merchant, "Toko A")
        try accept(model)
        await model.readPages()
        XCTAssertEqual(model.review?.fields.merchant, "Toko B")
        try accept(model)
        XCTAssertEqual(try stored().map(\.total).sorted(), [7500, 9000])
        XCTAssertEqual(drafts.all(), [])
        XCTAssertFalse(model.isBusy)
    }

    func testMessages() async throws {
        let topUp = model("OVO\nTop Up berhasil\nNominal Rp100.000")
        await topUp.capture(image, kind: .screenshot)
        XCTAssertEqual(topUp.message, "Ini uang masuk atau top-up, jadi tidak dicatat sebagai pengeluaran.")
        let blank = model("")
        await blank.capture(image, kind: .camera)
        XCTAssertEqual(blank.message, "Teks tidak terbaca. Coba foto ulang dengan cahaya lebih terang.")
    }

    func testEveryScannedPageIsCheckedAndSummarized() async throws {
        let model = model(pages: [receipt, ambiguous, "TOKO B\n22/12/2026\nTOTAL 9.000"])
        model.scan([{ self.image }, { self.image }, { self.image }])
        XCTAssertTrue(model.isBusy)
        await model.readPages()
        XCTAssertEqual(try stored().count, 0)
        XCTAssertEqual([model.reviewNumber, model.reviewCount], [1, 3])
        try accept(model)
        XCTAssertNil(model.toast)
        XCTAssertTrue(model.canContinue)

        await model.readPages()
        XCTAssertEqual([model.reviewNumber, model.reviewCount], [2, 3])
        model.cancelReview()
        await model.readPages()
        try accept(model)
        XCTAssertEqual(try stored().map(\.total).sorted(), [7500, 9000])
        XCTAssertFalse(model.isBusy)
        XCTAssertEqual(model.batch, .init(saved: 2, count: 3, spent: 16_500))
        XCTAssertEqual(model.reviewCount, 0)
    }

    func testUnreadablePagesAreNamedInOneMessage() async throws {
        let model = model(pages: ["", receipt])
        model.scan([{ self.image }, { self.image }, { nil }])
        await model.readPages()
        XCTAssertEqual(model.message, """
            Foto 1: Teks tidak terbaca. Coba foto ulang dengan cahaya lebih terang.
            Foto 3: Gambar tidak bisa diproses. Coba lagi.
            """)
        model.message = nil
        await model.readPages()
        try accept(model)
        XCTAssertFalse(model.isBusy)
        XCTAssertEqual(model.batch, .init(saved: 1, count: 3, spent: 7500))
    }

    func testBrokenPageShowsMessage() async throws {
        let model = model(receipt)
        model.scan([{ nil }])
        await model.readPages()
        XCTAssertEqual(model.message, "Gambar tidak bisa diproses. Coba lagi.")
        model.message = nil
        XCTAssertFalse(model.isBusy)
        XCTAssertNil(model.toast)
    }

    func testDeletedTransactionLeavesTheSummary() async throws {
        let model = model(pages: [receipt, ambiguous])
        model.scan([{ self.image }, { self.image }])
        await model.readPages()
        try accept(model)
        await model.readPages()
        try model.delete(XCTUnwrap(try stored().first))
        model.cancelReview()
        XCTAssertNil(model.toast)
        XCTAssertNil(model.batch)
    }

    func testDraftRules() {
        var draft = ReceiptDraft(
            fields: ReceiptFields(merchant: "Tanpa nama", date: nil, total: 5000, adminFee: nil, source: .paperReceipt),
            category: "Lainnya")
        XCTAssertEqual(draft.merchant, "")
        XCTAssertEqual(draft.problem(today: today), "Isi tanggal dulu")
        draft.date = Calendar.jakarta.date(byAdding: .day, value: 1, to: today)
        XCTAssertEqual(draft.problem(today: today), "Tanggal tidak boleh di masa depan")
        draft.date = today
        XCTAssertNil(draft.problem(today: today))
        let fields = draft.fields(source: .gopay)
        XCTAssertEqual(fields.merchant, "Tanpa nama")
        XCTAssertEqual(fields.date, DateComponents(year: 2026, month: 12, day: 22))
        XCTAssertEqual(fields.source, .gopay)
    }

    func testUpdateAndDelete() async throws {
        let model = model(receipt)
        await model.capture(image, kind: .camera)
        try accept(model)
        let transaction = try XCTUnwrap(model.toast)
        let photo = try XCTUnwrap(transaction.photoFilename)
        var draft = ReceiptDraft(transaction: transaction)
        draft.total = nil
        XCTAssertThrowsError(try model.update(transaction, with: draft))
        XCTAssertEqual(transaction.total, 7500)
        draft.total = 8000
        draft.category = "Tagihan"
        try model.update(transaction, with: draft)
        XCTAssertEqual(transaction.total, 8000)
        XCTAssertEqual(try remembered(), ["toko a": "Tagihan"])
        try model.delete(transaction)
        XCTAssertNil(model.toast)
        XCTAssertEqual(try stored().count, 0)
        XCTAssertFalse(photoExists(photo))
    }
}
