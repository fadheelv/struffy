import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum PhotoStore {
    enum Failure: Error { case encodingFailed }

    static let folder = SharedStore.directory.appendingPathComponent("Receipts", isDirectory: true)

    /// Menyimpan foto sebagai JPEG dan mengembalikan nama filenya.
    static func save(_ image: CGImage) throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Failure.encodingFailed }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure.encodingFailed }

        let filename = UUID().uuidString + ".jpg"
        try (data as Data).write(to: url(for: filename), options: .atomic)
        return filename
    }

    static func url(for filename: String) -> URL { folder.appendingPathComponent(filename) }

    static func delete(_ filename: String) { try? FileManager.default.removeItem(at: url(for: filename)) }
}
