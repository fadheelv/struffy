import CoreGraphics
import ReceiptKit
import ReceiptOCR
import SwiftData
import XCTest
@testable import Struffy

private struct FakeRecognizer: TextRecognizing {
    var text: String
    func lines(in image: CGImage) async throws -> [String] {
        text.split(separator: "\n").map(String.init)
    }
}

@MainActor
final class CaptureCoordinatorTests: XCTestCase {
    private var container: ModelContainer!
    private var image: CGImage!
    private var photosBefore: Set<String> = []

    private let receipt = "INDOMARET JL. MERDEKA 12\n22/12/2026 14:03\nTOTAL 7.500\nTUNAI 10.000"

    override func setUp() async throws {
        container = try SharedStore.container(inMemory: true)
        image = CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
        photosBefore = photos()
    }

    override func tearDown() async throws {
        newPhotos().forEach(PhotoStore.delete)
        container = nil
    }

    private func photos() -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: PhotoStore.folder.path)) ?? [])
    }
    private func newPhotos() -> Set<String> { photos().subtracting(photosBefore) }

    private func coordinator(_ text: String) -> CaptureCoordinator {
        CaptureCoordinator(context: container.mainContext, recognizer: FakeRecognizer(text: text)) {
            Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 15))!
        }
    }
    private func stored() throws -> [Transaction] { try container.mainContext.fetch(FetchDescriptor<Transaction>()) }

    func testConfidentReceiptIsSaved() async throws {
        guard case .saved(let transaction) = try await coordinator(receipt).process(image, kind: .camera) else { return XCTFail() }
        XCTAssertEqual(transaction.merchant, "INDOMARET JL. MERDEKA 12")
        XCTAssertEqual(transaction.total, 7500)
        XCTAssertEqual(transaction.category, "Belanja Harian")
        XCTAssertEqual(transaction.source, "paperReceipt")
        XCTAssertEqual(transaction.date, Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22)))
        XCTAssertEqual(transaction.ocrLines.count, 4)
        XCTAssertEqual(try stored().count, 1)
        XCTAssertEqual(newPhotos(), [try XCTUnwrap(transaction.photoFilename)])
    }

    func testRememberedCategoryWins() async throws {
        container.mainContext.insert(MerchantCategory(
            merchantKey: Categorizer.key(for: "INDOMARET JL. MERDEKA 12"), category: "Tagihan"))
        guard case .saved(let transaction) = try await coordinator(receipt).process(image, kind: .camera) else { return XCTFail() }
        XCTAssertEqual(transaction.category, "Tagihan")
    }

    func testAmbiguousTotalNeedsReviewAndIsNotSaved() async throws {
        let text = "TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 22.000"
        guard case .review(let fields, let reasons, let photo, let category, let lines) =
            try await coordinator(text).process(image, kind: .camera) else { return XCTFail() }
        XCTAssertNil(fields.total)
        XCTAssertEqual(reasons, [.totalAmbiguous([20000, 22000])])
        XCTAssertEqual(category, "Lainnya")
        XCTAssertEqual(lines.count, 4)
        XCTAssertEqual(newPhotos(), [photo])
        XCTAssertEqual(try stored().count, 0)
    }

    func testSameReceiptTwiceIsDuplicate() async throws {
        guard case .saved = try await coordinator(receipt).process(image, kind: .camera) else { return XCTFail() }
        guard case .duplicate(let fields, _, _, _) = try await coordinator(receipt).process(image, kind: .camera) else { return XCTFail() }
        XCTAssertEqual(fields.total, 7500)
        XCTAssertEqual(try stored().count, 1)
    }

    func testTopUpIsRejectedWithoutKeepingPhoto() async throws {
        let text = "OVO\nTop Up berhasil\n22/12/2026\nNominal Rp100.000"
        guard case .rejected(.incomingMoney) = try await coordinator(text).process(image, kind: .screenshot) else { return XCTFail() }
        XCTAssertEqual(newPhotos(), [])
        XCTAssertEqual(try stored().count, 0)
    }

    func testUnreadablePhotoThrowsWithoutKeepingPhoto() async throws {
        do {
            _ = try await coordinator("").process(image, kind: .camera)
            XCTFail("Harus gagal")
        } catch { XCTAssertEqual(error as? CaptureError, .noText) }
        XCTAssertEqual(newPhotos(), [])
    }

    func testSaveRefusesMissingFields() throws {
        let date = DateComponents(year: 2026, month: 12, day: 22)
        let cases: [(Int?, DateComponents?, CaptureError)] = [
            (nil, date, .totalMissing), (0, date, .totalMissing), (5000, nil, .dateMissing),
        ]
        for (total, date, expected) in cases {
            let fields = ReceiptFields(merchant: "Toko A", date: date, total: total, adminFee: nil, source: .paperReceipt)
            XCTAssertThrowsError(try coordinator("").save(fields, category: "Lainnya", photoFilename: nil, ocrLines: [])) {
                XCTAssertEqual($0 as? CaptureError, expected)
            }
        }
        XCTAssertEqual(try stored().count, 0)
    }
}
