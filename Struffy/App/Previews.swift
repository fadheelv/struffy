#if DEBUG
import ReceiptOCR
import SwiftData
import SwiftUI

// Pratinjau untuk kanvas Xcode. Semuanya memakai data contoh di memori, jadi catatan asli tidak tersentuh.

/// Menyiapkan data, model, dan lingkungan yang sama dengan `StruffyApp`.
private struct PreviewScreen<Content: View>: View {
    private let container: ModelContainer
    private let model: CaptureModel
    private let content: (CaptureModel) -> Content

    init(isEmpty: Bool = false, @ViewBuilder content: @escaping (CaptureModel) -> Content) {
        let container = try! DemoData.container(isEmpty: isEmpty)
        self.container = container
        self.content = content
        model = CaptureModel(
            coordinator: CaptureCoordinator(context: container.mainContext, recognizer: VisionTextRecognizer()),
            drafts: DemoData.drafts)
    }

    var body: some View {
        content(model)
            .modelContainer(container)
            .struffyText()
            .tint(Theme.accent)
            .environment(\.locale, Locale(identifier: "id_ID"))
            .environment(\.calendar, .jakarta)
            .environment(\.timeZone, Calendar.jakarta.timeZone)
    }
}

#Preview("Beranda") {
    PreviewScreen { HomeView(model: $0) }
}

#Preview("Beranda kosong") {
    PreviewScreen(isEmpty: true) { HomeView(model: $0) }
}

#Preview("Cek hasil") {
    PreviewScreen { model in
        if let pending = DemoData.review() { ReviewView(pending: pending, model: model) }
    }
}

#Preview("Rekap") {
    PreviewScreen { _ in NavigationStack { SummaryView() } }
}

#Preview("Maskot") {
    VStack(spacing: 40) {
        Mascot(mood: .ready, height: 140)
        Mascot(mood: .reading, height: 140)
        Mascot(mood: .happy, height: 140)
        Wordmark(size: 52)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.machine)
}
#endif
