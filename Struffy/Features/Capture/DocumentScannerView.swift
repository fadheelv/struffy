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

    /// Halaman pertama, atau `nil` kalau dibatalkan atau gagal.
    let onFinish: (CGImage?) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onFinish: (CGImage?) -> Void

        init(onFinish: @escaping (CGImage?) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) {
            onFinish(scan.pageCount > 0 ? scan.imageOfPage(at: 0).uprightCGImage : nil)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onFinish(nil) }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFailWithError error: Error
        ) { onFinish(nil) }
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
