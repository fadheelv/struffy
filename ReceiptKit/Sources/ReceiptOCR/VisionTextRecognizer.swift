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
            let box = observation.boundingBox
            return TextBox(text: text, minX: box.minX, minY: 1 - box.maxY, maxX: box.maxX, maxY: 1 - box.minY)
        }
        return LineAssembler.lines(from: boxes)
    }
}
