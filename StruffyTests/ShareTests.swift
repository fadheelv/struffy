import CoreGraphics
import ImageIO
import ReceiptKit
import ReceiptOCR
import SwiftData
import UniformTypeIdentifiers
import XCTest
@testable import Struffy

private struct FixedRecognizer: TextRecognizing {
    var text: String
    func lines(in image: CGImage) async throws -> [String] { text.split(separator: "\n").map(String.init) }
}

@MainActor
final class ShareTests: XCTestCase {
    private var container: ModelContainer!
    private var drafts: PendingStore!
    private var image: CGImage!
    private let today = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 15))!
    private let gopay = "Pembayaran Berhasil\nKopi Kenangan\n22 Des 2026\nTotal Rp26.000"
    private let receipt = "TOKO A\n22/12/2026\nTOTAL 7.500"
    private let ambiguous = "TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 22.000"

    override func setUp() async throws {
        container = try SharedStore.container(inMemory: true)
        drafts = PendingStore(folder: FileManager.default.temporaryDirectory
            .appendingPathComponent("pending-\(UUID().uuidString)", isDirectory: true))
        image = Self.image(width: 4, height: 4)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: drafts.folder)
        try container.mainContext.fetch(FetchDescriptor<Transaction>()).compactMap(\.photoFilename)
            .forEach(PhotoStore.delete)
        container = nil
    }

    private static func image(width: Int, height: Int) -> CGImage {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!.makeImage()!
    }

    private func coordinator(_ text: String) -> CaptureCoordinator {
        let today = today
        return CaptureCoordinator(
            context: container.mainContext, recognizer: FixedRecognizer(text: text), today: { today })
    }

    private func share(_ text: String, kind: InputKind = .camera) async throws -> String {
        try await ShareFlow.handle(image, kind: kind, coordinator: coordinator(text), drafts: drafts)
    }

    private func stored() throws -> [Transaction] { try container.mainContext.fetch(FetchDescriptor<Transaction>()) }

    // Step 2: Share Extension punya batas memori kecil, jadi gambar dikecilkan dulu.
    func testSharedImageIsShrunkTo2048() throws {
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, Self.image(width: 1179, height: 2556), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        let shrunk = try XCTUnwrap(ImageLoader.cgImage(from: data as Data, maxPixels: ShareFlow.maxPixels))
        XCTAssertEqual(ShareFlow.maxPixels, 2048)
        XCTAssertEqual(max(shrunk.width, shrunk.height), 2048)
    }

    func testConfidentIsSavedWithMessage() async throws {
        let message = try await share(receipt)
        XCTAssertEqual(message, "Tersimpan: Toko A \(Rupiah.format(7500))")
        XCTAssertEqual(try stored().count, 1)
        XCTAssertNil(drafts.first())
    }

    func testRejectedUsesSameMessageAsApp() async throws {
        let message = try await share("Top Up Berhasil\nGoPay\n22 Des 2026\nTotal Rp50.000", kind: .screenshot)
        XCTAssertEqual(message, CaptureMessage.incomingMoney)
        XCTAssertEqual(try stored().count, 0)
        XCTAssertNil(drafts.first())
    }

    func testReviewBecomesDraftNotTransaction() async throws {
        let message = try await share(ambiguous)
        XCTAssertEqual(message, ShareFlow.needsReview)
        XCTAssertEqual(try stored().count, 0)
        let draft = try XCTUnwrap(drafts.first())
        XCTAssertEqual(draft.fields.merchant, "Toko A")
        XCTAssertEqual(draft.reasons, [.totalAmbiguous([20000, 22000])])
        XCTAssertTrue(FileManager.default.fileExists(atPath: PhotoStore.url(for: draft.photoFilename).path))
        PhotoStore.delete(draft.photoFilename)
    }

    // Back Tap: hasil yang jelas pun menunggu dicek.
    func testShortcutNeverSavesByItself() async throws {
        let message = try await ShareFlow.handle(
            image, kind: .camera, coordinator: coordinator(receipt), drafts: drafts, autoSave: false)
        XCTAssertEqual(message, "Toko A \(Rupiah.format(7500)) siap dicek. Buka Struffy untuk menyimpannya.")
        XCTAssertEqual(try stored().count, 0)
        let draft = try XCTUnwrap(drafts.first())
        XCTAssertEqual(draft.reasons, [])
        PhotoStore.delete(draft.photoFilename)
    }

    // Ketukan bisa tersenggol di layar apa saja, jadi layar tanpa nominal tidak boleh menumpuk draf dan foto.
    func testShortcutKeepsNothingWithoutAmount() async throws {
        let photos = PhotoStore.url(for: "x").deletingLastPathComponent().path
        let before = (try? FileManager.default.contentsOfDirectory(atPath: photos).count) ?? 0
        for text in ["Pengaturan\nWi-Fi\nBluetooth", ""] {
            let message = try await ShareFlow.handle(
                image, kind: .screenshot, coordinator: coordinator(text), drafts: drafts, autoSave: false)
            XCTAssertEqual(message, CaptureMessage.noAmount)
        }
        XCTAssertNil(drafts.first())
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: photos).count) ?? 0, before)
    }

    func testShortcutMessageLeavesOutUnreadName() async throws {
        let message = try await ShareFlow.handle(
            image, kind: .screenshot, coordinator: coordinator(gopay + "\nGoPay"), drafts: drafts, autoSave: false)
        XCTAssertEqual(message, "\(Rupiah.format(26000)) siap dicek. Buka Struffy untuk menyimpannya.")
        PhotoStore.delete(try XCTUnwrap(drafts.first()).photoFilename)
    }

    func testShortcutKeepsAmbiguousTotalForReview() async throws {
        let message = try await ShareFlow.handle(
            image, kind: .camera, coordinator: coordinator(ambiguous), drafts: drafts, autoSave: false)
        XCTAssertEqual(message, ShareFlow.needsReview)
        PhotoStore.delete(try XCTUnwrap(drafts.first()).photoFilename)
    }

    func testDuplicateBecomesDraftNotTransaction() async throws {
        _ = try await share(receipt)
        let message = try await share(receipt)
        XCTAssertEqual(message, ShareFlow.needsReview)
        XCTAssertEqual(try stored().count, 1)
        let draft = try XCTUnwrap(drafts.first())
        XCTAssertTrue(draft.isDuplicate)
        PhotoStore.delete(draft.photoFilename)
    }

    // Step 3: draf dibuka di aplikasi, lalu dihapus setelah disimpan atau dibatalkan.
    func testDraftOpensInAppAndIsRemovedAfterSaving() async throws {
        _ = try await share(ambiguous)
        let model = CaptureModel(coordinator: coordinator(ambiguous), drafts: drafts)
        model.openSharedDraft()
        let pending = try XCTUnwrap(model.review)
        var draft = ReceiptDraft(fields: pending.fields, category: pending.category)
        draft.total = 22000
        XCTAssertEqual(try model.finishReview(draft), .saved)
        XCTAssertEqual(try stored().map(\.total), [22000])
        XCTAssertNil(drafts.first())
    }

    func testDuplicateDraftIsMarkedInReview() async throws {
        _ = try await share(receipt)
        _ = try await share(receipt)
        let model = CaptureModel(coordinator: coordinator(receipt), drafts: drafts)
        model.openSharedDraft()
        XCTAssertEqual(model.review?.isDuplicate, true)
        model.cancelReview()
    }

    func testCancelledDraftIsRemovedWithPhoto() async throws {
        _ = try await share(ambiguous)
        let photo = try XCTUnwrap(drafts.first()).photoFilename
        let model = CaptureModel(coordinator: coordinator(ambiguous), drafts: drafts)
        model.openSharedDraft()
        XCTAssertNotNil(model.review)
        model.cancelReview()
        XCTAssertNil(drafts.first())
        XCTAssertFalse(FileManager.default.fileExists(atPath: PhotoStore.url(for: photo).path))
    }

    func testDraftDoesNotReplaceOpenReview() async throws {
        _ = try await share(ambiguous)
        let model = CaptureModel(coordinator: coordinator(ambiguous), drafts: drafts)
        await model.capture(image, kind: .camera)
        let open = try XCTUnwrap(model.review)
        model.openSharedDraft()
        XCTAssertEqual(model.review?.id, open.id)
        model.cancelReview()
        PhotoStore.delete(try XCTUnwrap(drafts.first()).photoFilename)
    }

    func testDraftsOpenOldestFirstAndBrokenFilesAreSkipped() throws {
        let fields = ReceiptFields(merchant: "A", date: nil, total: nil, adminFee: nil, source: .gopay)
        let old = PendingDraft(fields: fields, reasons: [.totalMissing], photoFilename: "a.jpg", category: "Lainnya",
                               ocrLines: [], isDuplicate: false, createdAt: Date(timeIntervalSince1970: 1))
        var new = old
        new.id = UUID()
        new.createdAt = Date(timeIntervalSince1970: 2)
        try drafts.save(new)
        try drafts.save(old)
        try Data("rusak".utf8).write(to: drafts.folder.appendingPathComponent("rusak.json"))
        XCTAssertEqual(drafts.first()?.id, old.id)
        drafts.remove(old.id)
        XCTAssertEqual(drafts.first()?.id, new.id)
    }
}
