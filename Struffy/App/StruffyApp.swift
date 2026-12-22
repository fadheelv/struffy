import OSLog
import ReceiptKit
import ReceiptOCR
import SwiftData
import SwiftUI

@main
struct StruffyApp: App {
    private let container: ModelContainer?
    @State private var model: CaptureModel?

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
                    HomeView(model: model).modelContainer(container)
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
