import SwiftUI
import VisionKit

/// Pemindai dokumen bawaan iOS: memotong dan meluruskan struk otomatis.
struct DocumentScannerView: UIViewControllerRepresentable {
    /// Di simulator VisionKit dan UIImagePickerController sama-sama mengaku ada kamera,
    /// tapi pemindainya gagal dengan "Tidak dapat mengambil media". Jadi simulator dikecualikan langsung.
    static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        VNDocumentCameraViewController.isSupported
        #endif
    }

    /// Semua halaman, atau kosong kalau dibatalkan atau gagal. VisionKit tidak bisa dibatasi ke satu halaman.
    let onFinish: ([CaptureModel.Page]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onFinish: ([CaptureModel.Page]) -> Void

        init(onFinish: @escaping ([CaptureModel.Page]) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) {
            onFinish((0..<scan.pageCount).map { index in { scan.imageOfPage(at: index).uprightCGImage } })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onFinish([]) }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFailWithError error: Error
        ) { onFinish([]) }
    }
}

private extension UIImage {
    /// `cgImage` mengabaikan `imageOrientation`, jadi gambar yang diputar digambar ulang dulu.
    var uprightCGImage: CGImage? {
        if imageOrientation == .up, let cgImage { return cgImage }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(at: .zero) }.cgImage
    }
}
