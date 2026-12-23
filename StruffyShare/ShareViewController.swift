import OSLog
import ReceiptKit
import ReceiptOCR
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Menerima satu screenshot dari lembar Bagikan, membacanya di perangkat, lalu menutup diri.
final class ShareViewController: UIViewController {
    private let status = ShareStatus()

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        let host = UIHostingController(rootView: ShareView(status: status) { [weak self] in self?.finish() })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await run() }
    }

    private func run() async {
        status.message = await read()
        status.isDone = true
        try? await Task.sleep(for: .seconds(2))
        finish()
    }

    private func read() async -> String {
        guard let provider = (extensionContext?.inputItems as? [NSExtensionItem])?
            .flatMap({ $0.attachments ?? [] })
            .first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }),
            let data = try? await provider.loadData(for: .image),
            let image = ImageLoader.cgImage(from: data, maxPixels: ShareFlow.maxPixels)
        else { return "Gambar tidak bisa dibuka. Coba bagikan gambar lain." }

        do {
            let container = try SharedStore.container()
            let coordinator = CaptureCoordinator(context: container.mainContext, recognizer: VisionTextRecognizer())
            return try await ShareFlow.handle(image, kind: .screenshot, coordinator: coordinator, drafts: .shared)
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "share").error("\(error)")
            return CaptureMessage.failed
        }
    }

    /// Dipanggil dari tombol Tutup atau otomatis setelah 2 detik, tapi hanya sekali.
    private var isFinished = false
    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        extensionContext?.completeRequest(returningItems: nil)
    }
}

@MainActor @Observable
private final class ShareStatus {
    var message = "Membaca gambar…"
    var isDone = false
}

private struct ShareView: View {
    let status: ShareStatus
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Mascot(mood: status.isDone ? .ready : .reading, height: 110).padding(.bottom, 10)
            PrinterSlot()
            VStack(spacing: 18) {
                Text(status.message)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                if status.isDone { Button("Tutup", action: close).buttonStyle(PrimaryButtonStyle()) }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 36)
            .frame(maxWidth: .infinity)
            .paper(torn: .bottom)
            .padding(.horizontal, 12)
            .padding(.top, -9)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CounterBackground())
        .struffyText()
    }
}

private extension NSItemProvider {
    func loadData(for type: UTType) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            _ = loadDataRepresentation(for: type) { data, error in
                if let data { continuation.resume(returning: data) } else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                }
            }
        }
    }
}
