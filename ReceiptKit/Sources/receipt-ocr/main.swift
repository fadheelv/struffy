#if os(macOS)
import AppKit
import Foundation
import ImageIO
import PDFKit
import ReceiptKit
import ReceiptOCR

let usage = "Pakai: receipt-ocr <gambar atau pdf> [--kind camera|screenshot] [--fixture <nama>] [--save-image <png>]"

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// JPG, PNG, atau HEIC lewat ImageIO; halaman pertama untuk PDF.
func loadImage(_ url: URL) -> CGImage? {
    if url.pathExtension.lowercased() == "pdf" {
        guard let page = PDFDocument(url: url)?.page(at: 0) else { return nil }
        let size = page.bounds(for: .mediaBox).size
        let scale = 3000 / max(size.width, size.height)
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return page.thumbnail(of: target, for: .mediaBox).cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = info[kCGImagePropertyPixelWidth] as? Int,
          let height = info[kCGImagePropertyPixelHeight] as? Int
    else { return nil }
    // Lewat thumbnail ukuran penuh supaya orientasi EXIF dari foto iPhone ikut diterapkan.
    return CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: max(width, height),
    ] as CFDictionary)
}

/// Menyimpan gambar yang benar-benar dibaca OCR, untuk mengecek hasil pelurusan.
func writeImage(_ image: CGImage, to url: URL) throws {
    guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
    try data.write(to: url)
}

func writeFixture(_ name: String, lines: [String], kind: String, outcome: ParseOutcome) throws {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/ReceiptKitTests/Fixtures")
    let text = folder.appendingPathComponent(name + ".txt")
    let json = folder.appendingPathComponent(name + ".json")
    // JSON yang sudah ada mungkin hasil koreksi tangan, jadi tidak pernah ditimpa.
    for url in [text, json] where FileManager.default.fileExists(atPath: url.path) {
        fail("\(url.lastPathComponent) sudah ada. Pakai nama lain atau hapus dulu.")
    }

    let fields: ReceiptFields?
    switch outcome {
    case .confident(let f), .needsReview(let f, _): fields = f
    case .rejected: fields = nil
    }
    let merchant = fields.flatMap { $0.merchant == "Tanpa nama" ? nil : $0.merchant }
    let date = fields?.date.map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
    let object: [String: Any] = [
        "kind": kind,
        "merchant": merchant ?? NSNull(),
        "date": date ?? NSNull(),
        "total": fields?.total ?? NSNull(),
    ]
    let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    try (lines.joined(separator: "\n") + "\n").write(to: text, atomically: true, encoding: .utf8)
    try (data + Data("\n".utf8)).write(to: json)
    print("\nDitulis: \(text.path)\n         \(json.path)")
    print("Isi JSON adalah tebakan parser. Cek dan koreksi, lalu hapus nama dan nomor rekening pribadi dari TXT sebelum commit.")
}

var path: String?
var kindName = "camera"
var fixture: String?
var saveImage: String?
var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--kind", "--fixture", "--save-image":
        guard !arguments.isEmpty else { fail(usage) }
        let value = arguments.removeFirst()
        switch argument {
        case "--kind": kindName = value
        case "--fixture": fixture = value
        default: saveImage = value
        }
    default:
        guard path == nil, !argument.hasPrefix("--") else { fail(usage) }
        path = argument
    }
}
guard let path, ["camera", "screenshot"].contains(kindName) else { fail(usage) }
if let fixture, fixture.isEmpty || fixture.contains("/") || fixture == "baseline" {
    fail("Nama fixture tidak valid: \(fixture)")
}
guard var image = loadImage(URL(fileURLWithPath: path)) else { fail("Gambar tidak bisa dibuka: \(path)") }

do {
    if kindName == "camera" { image = try rectifyDocument(image) }
    if let saveImage { try writeImage(image, to: URL(fileURLWithPath: saveImage)) }
    let lines = try await VisionTextRecognizer().lines(in: image)
    let outcome = ReceiptParser.parse(lines: lines, kind: kindName == "camera" ? .camera : .screenshot, today: Date())
    print(lines.joined(separator: "\n"))
    print("\n\(outcome)")
    if let fixture { try writeFixture(fixture, lines: lines, kind: kindName, outcome: outcome) }
} catch {
    fail("Gagal: \(error)")
}
#endif
