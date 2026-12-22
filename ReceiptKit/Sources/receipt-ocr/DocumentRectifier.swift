#if os(macOS)
import CoreImage
import Vision

/// Memotong dan meluruskan struk di foto biasa, meniru hasil pemindai dokumen VisionKit
/// di aplikasi. Mengembalikan gambar asli kalau struknya tidak ketemu.
func rectifyDocument(_ image: CGImage) throws -> CGImage {
    let request = VNDetectDocumentSegmentationRequest()
    try VNImageRequestHandler(cgImage: image).perform([request])
    guard let document = request.results?.first, document.confidence > 0.5 else { return image }

    let input = CIImage(cgImage: image)
    // Kertas yang melengkung keluar sedikit dari empat sudutnya, jadi sudutnya dilebarkan 20% dari tengah.
    let corners = [document.topLeft, document.topRight, document.bottomLeft, document.bottomRight]
    let center = CGPoint(x: corners.map(\.x).reduce(0, +) / 4, y: corners.map(\.y).reduce(0, +) / 4)
    func corner(_ point: CGPoint) -> CIVector {
        let x = min(max(center.x + (point.x - center.x) * 1.2, 0), 1)
        let y = min(max(center.y + (point.y - center.y) * 1.2, 0), 1)
        return CIVector(x: x * input.extent.width, y: y * input.extent.height)
    }
    let output = input.applyingFilter("CIPerspectiveCorrection", parameters: [
        "inputTopLeft": corner(document.topLeft),
        "inputTopRight": corner(document.topRight),
        "inputBottomLeft": corner(document.bottomLeft),
        "inputBottomRight": corner(document.bottomRight),
    ])
    return CIContext().createCGImage(output, from: output.extent) ?? image
}
#endif
