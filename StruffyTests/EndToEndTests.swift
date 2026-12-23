import ReceiptKit
import ReceiptOCR
import SwiftData
import UIKit
import XCTest
@testable import Struffy

/// Gambar PNG dibuka, dibaca Vision, lalu disimpan: sama seperti alur Pilih screenshot, tanpa layarnya.
@MainActor
final class EndToEndTests: XCTestCase {
    private func screenshot(_ rows: [(String, String)]) -> Data {
        let size = CGSize(width: 900, height: 80 * rows.count + 100)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let style: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 34), .foregroundColor: UIColor.black]
            for (index, row) in rows.enumerated() {
                let y = CGFloat(50 + index * 80)
                (row.0 as NSString).draw(at: CGPoint(x: 50, y: y), withAttributes: style)
                let width = (row.1 as NSString).size(withAttributes: style).width
                (row.1 as NSString).draw(at: CGPoint(x: 850 - width, y: y), withAttributes: style)
            }
        }
    }

    private func capture(_ rows: [(String, String)], in container: ModelContainer) async throws -> CaptureModel {
        let today = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 15))!
        let model = CaptureModel(coordinator: CaptureCoordinator(
            context: container.mainContext, recognizer: VisionTextRecognizer(), today: { today }))
        let image = try XCTUnwrap(ImageLoader.cgImage(from: screenshot(rows)))
        await model.capture(image, kind: .screenshot)
        return model
    }

    func testGoPayScreenshotIsReadCompletely() async throws {
        let container = try SharedStore.container(inMemory: true)
        let model = try await capture([
            ("GoPay", ""), ("Pembayaran berhasil", ""), ("22 Des 2026, 14:03", ""), ("Merchant", "Kopi Kenangan"),
            ("Nominal", "Rp25.000"), ("Biaya admin", "Rp1.000"), ("Total bayar", "Rp26.000"),
        ], in: container)
        let pending = try XCTUnwrap(model.review)
        XCTAssertEqual(pending.reasons, [])
        XCTAssertEqual(pending.fields.merchant, "Kopi Kenangan")
        XCTAssertEqual(pending.fields.total, 25000)
        XCTAssertEqual(pending.fields.adminFee, 1000)
        XCTAssertEqual(pending.category, "Makan & Minum")
        model.cancelReview()
    }

    func testUnknownAppNeedsReview() async throws {
        let container = try SharedStore.container(inMemory: true)
        let model = try await capture([("Aplikasi X", ""), ("22/12/2026", ""), ("TOTAL", "15.000")], in: container)
        XCTAssertEqual(try XCTUnwrap(model.review).reasons, [.unknownScreenshotSource])
        model.cancelReview()
    }
}
