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
        // Judul navigasi digambar UIKit, jadi tidak ikut `struffyText()`.
        UINavigationBar.appearance().titleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .headline)
                .scaledFont(for: .rounded(size: 17, weight: .semibold), maximumPointSize: 22),
        ]
        do {
            let container = try Self.makeContainer()
            self.container = container
            let model = CaptureModel(
                coordinator: CaptureCoordinator(context: container.mainContext, recognizer: VisionTextRecognizer()),
                drafts: Self.drafts)
            #if DEBUG
            if DemoData.isEnabled { DemoData.apply(to: model, in: container) }
            #endif
            _model = State(initialValue: model)
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "storage").error("\(error)")
            container = nil
        }
    }

    private static var drafts: PendingStore {
        #if DEBUG
        if DemoData.isEnabled { return DemoData.drafts }
        #endif
        return .shared
    }

    private static func makeContainer() throws -> ModelContainer {
        #if DEBUG
        if DemoData.isEnabled { return try DemoData.container() }
        #endif
        return try SharedStore.container()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container, let model {
                    HomeView(model: model)
                        .id(seenChange)
                        .modelContainer(container)
                        .onChange(of: scenePhase, initial: true) { _, phase in
                            if phase == .background { SharedStore.refreshWidget() }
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
            .struffyText()
            .tint(Theme.accent)
            .environment(\.locale, Locale(identifier: "id_ID"))
            .environment(\.calendar, .jakarta)
            .environment(\.timeZone, Calendar.jakarta.timeZone)
        }
    }
}
