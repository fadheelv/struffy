import OSLog
import ReceiptKit
import ReceiptOCR
import SwiftData
import SwiftUI

@main
struct StruffyApp: App {
    private let container: ModelContainer?
    @State private var model: CaptureModel?
    @Environment(\.scenePhase) private var scenePhase
    /// Berubah kalau Share Extension menyimpan transaksi, supaya Beranda membaca ulang database.
    @State private var seenChange = SharedStore.lastChange

    init() {
        do {
            let container = try SharedStore.container()
            self.container = container
            _model = State(initialValue: CaptureModel(coordinator: CaptureCoordinator(
                context: container.mainContext, recognizer: VisionTextRecognizer())))
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "storage").error("\(error)")
            container = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container, let model {
                    HomeView(model: model)
                        .id(seenChange)
                        .modelContainer(container)
                        .onChange(of: scenePhase, initial: true) { _, phase in
                            guard phase == .active else { return }
                            if SharedStore.lastChange != seenChange { seenChange = SharedStore.lastChange }
                            model.openSharedDraft()
                        }
                } else {
                    ContentUnavailableView(
                        "Data tidak bisa dibuka", systemImage: "externaldrive.badge.exclamationmark",
                        description: Text("Tutup Struffy lalu buka lagi. Catatanmu tidak dihapus."))
                }
            }
            .tint(Theme.accent)
            .environment(\.locale, Locale(identifier: "id_ID"))
            .environment(\.calendar, .jakarta)
            .environment(\.timeZone, Calendar.jakarta.timeZone)
        }
    }
}
