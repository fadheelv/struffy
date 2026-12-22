import CoreGraphics
import Foundation
import ReceiptKit
import Vision

public protocol TextRecognizing {
    func lines(in image: CGImage) async throws -> [String]
}

/// OCR di perangkat lewat Vision, tanpa jaringan.
public struct VisionTextRecognizer: TextRecognizing {
    public init() {}

    public func lines(in image: CGImage) async throws -> [String] {
        // `perform` memblokir thread, jadi dijalankan di luar thread pemanggil.
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try Self.recognize(image) })
            }
        }
    }

    private static func recognize(_ image: CGImage) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let supported = try request.supportedRecognitionLanguages()
        request.recognitionLanguages = ["id-ID", "en-US"].filter(supported.contains)

        try VNImageRequestHandler(cgImage: image).perform([request])

        let boxes = (request.results ?? []).compactMap { observation -> TextBox? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            // Vision memakai asal di kiri bawah, TextBox di kiri atas.
            // boundingBox ikut membesar kalau teksnya miring, jadi tinggi diambil dari sudut-sudutnya.
            let o = observation
            let centerY = 1 - (o.topLeft.y + o.topRight.y + o.bottomLeft.y + o.bottomRight.y) / 4
            let height = (o.topLeft.y + o.topRight.y - o.bottomLeft.y - o.bottomRight.y) / 2
            let width = o.topRight.x + o.bottomRight.x - o.topLeft.x - o.bottomLeft.x
            let rise = o.topRight.y + o.bottomRight.y - o.topLeft.y - o.bottomLeft.y
            return TextBox(
                text: text,
                minX: o.boundingBox.minX, minY: centerY - height / 2,
                maxX: o.boundingBox.maxX, maxY: centerY + height / 2,
                slope: width > 0 ? -rise / width : 0
            )
        }
        return LineAssembler.lines(from: boxes)
    }
}
