import AppIntents
import OSLog
import ReceiptOCR

/// Aksi "Catat Screenshot" di aplikasi Shortcuts, untuk dipasang ke Ketuk Bagian Belakang.
/// Hasilnya selalu masuk antrean Cek hasil, karena pemicunya bisa tersenggol dan pengguna belum melihat hasil bacanya.
struct RecordScreenshotIntent: AppIntent {
    static let title: LocalizedStringResource = "Catat Screenshot"
    static let description = IntentDescription(
        "Membaca screenshot bukti bayar di iPhone, lalu menyiapkannya untuk dicek di Struffy.")

    /// Tersambung sendiri ke hasil tindakan sebelumnya, yaitu Ambil Tangkapan Layar.
    @Parameter(title: "Screenshot", supportedTypeIdentifiers: ["public.image"], inputConnectionBehavior: .connectToPreviousIntentResult)
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary { Summary("Catat \(\.$screenshot)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let image = ImageLoader.cgImage(from: screenshot.data, maxPixels: ShareFlow.maxPixels) else {
            return .result(dialog: "Gambar tidak bisa dibuka.")
        }
        do {
            let container = try SharedStore.container()
            let coordinator = CaptureCoordinator(context: container.mainContext, recognizer: VisionTextRecognizer())
            let message = try await ShareFlow.handle(
                image, kind: .screenshot, coordinator: coordinator, drafts: .shared, autoSave: false)
            return .result(dialog: "\(message)")
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "shortcut").error("\(error)")
            return .result(dialog: "\(CaptureMessage.failed)")
        }
    }
}
