import PhotosUI
import ReceiptKit
import SwiftData
import SwiftUI

struct HomeView: View {
    @Bindable var model: CaptureModel
    @Query(sort: [SortDescriptor(\Transaction.date, order: .reverse), SortDescriptor(\Transaction.createdAt, order: .reverse)])
    private var transactions: [Transaction]

    enum Route: Hashable { case detail(Transaction, isEditing: Bool = false), summary(Date), data, backTap }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path: [Route] = []
    @State private var isScanning = false
    @State private var scannedPages: [CaptureModel.Page] = []
    /// Setelah struk dari kamera tersimpan, tombolnya mengajak memfoto struk berikutnya.
    @State private var lastWasCamera = false
    @State private var pickedItem: PhotosPickerItem?
    /// Panjang kertas yang belum keluar dari celah mesin.
    @State private var unprinted = openingFeed
    /// `nil` setelah pembukaan selesai. Hanya diputar saat aplikasi baru dibuka, bukan saat kembali dari latar belakang.
    @State private var opening: OpeningView.Step? = .launch
    @State private var isOpening = true
    @State private var targets = OpeningView.Targets()
    /// Lebih tinggi dari layar iPhone mana pun, supaya kertasnya mulai keluar tepat di celah.
    private static let openingFeed: CGFloat = 900
    @State private var printedLines = 0
    /// Setiap struk selesai tercetak, sinar pemindai menyapu kode batangnya sekali.
    @State private var sweeps = 0
    /// Lirikan maskot ke batang yang sedang dipindai.
    @State private var gaze: CGFloat?

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                printerPanel.zIndex(1)
                // Area gulirnya mulai tepat di celah, jadi kertasnya terpotong di sana dan tampak masuk ke mesin.
                ScrollView {
                    VStack(spacing: 28) {
                        ForEach(MonthReport.history(transactions)) { report in
                            slip(report, isCurrent: Calendar.jakarta.isDate(report.month, equalTo: .now, toGranularity: .month))
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.bottom, 28)
                    .mask(alignment: .top) {
                        // Selama pembukaan, yang keluar dari mesin satu lembar setinggi layar dengan ujung sobek.
                        if isOpening { TornPaper().frame(height: Self.openingFeed) } else { Rectangle().padding(-700) }
                    }
                    .offset(y: -unprinted)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { targets.slot = $0 }
                .scrollIndicators(.hidden)
                .overlay(alignment: .top) {
                    // Bayangan bibir celah di atas kertas yang keluar.
                    LinearGradient(colors: [Theme.slot.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 16)
                        .padding(.horizontal, 26)
                        .allowsHitTesting(false)
                }
                .background(alignment: .top) {
                    PrinterBody().frame(height: PrinterBody.height).padding(.top, PrinterBody.lip - PrinterBody.height)
                    PrinterSlot().padding(.horizontal, 16).offset(y: -9)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
            .background(CounterBackground())
            .navigationTitle("Struffy")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .detail(let transaction, let isEditing):
                    DetailView(transaction: transaction, model: model, isEditing: isEditing)
                case .summary(let month): SummaryView(month: month)
                case .data: DataView()
                case .backTap: BackTapGuide()
                }
            }
        }
        .task {
            guard opening == .launch else { return }
            await open()
        }
        .overlay {
            if let opening { OpeningView(step: opening, targets: targets).transition(.opacity) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: printedLines)
        // Hasil scan diproses setelah pemindai tertutup, supaya layar Cek hasil bisa langsung tampil.
        .fullScreenCover(isPresented: $isScanning, onDismiss: readScannedPages) {
            DocumentScannerView { pages in
                scannedPages = pages
                isScanning = false
            }
            .ignoresSafeArea()
        }
        .onOpenURL { url in
            if url == WidgetLink.camera, DocumentScannerView.isSupported { model.wantsCamera = true }
        }
        .task(id: canOpenCamera) {
            guard canOpenCamera else { return }
            // Struk yang belum dicek dibuka lebih dulu saat aplikasi aktif, dan lembar yang baru ditutup perlu selesai turun.
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            model.wantsCamera = false
            path = []
            isScanning = true
        }
        .sheet(item: Binding(get: { model.review }, set: { _ in })) {
            // Tanpa id, SwiftUI memakai ulang isian struk sebelumnya untuk struk berikutnya.
            ReviewView(pending: $0, model: model).id($0.id)
        }
        .onChange(of: model.canContinue) { _, canContinue in
            guard canContinue, !model.isReading else { return }
            Task {
                // Layar Cek hasil atau pesan sebelumnya ditutup dulu.
                try? await Task.sleep(for: .milliseconds(500))
                await model.readPages()
            }
        }
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await readScreenshot(item) }
        }
        .alert(
            model.message ?? "",
            isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })
        ) {}
        .task(id: model.toast?.id) {
            guard model.toast != nil else { return }
            await feedPaper(84, lines: 6, haptics: true)
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { withAnimation { model.toast = nil } }
        }
    }

    /// Bagian depan mesin: maskot yang ekspresinya mengikuti keadaan, nama aplikasi, dan tombol Rekap.
    private var printerPanel: some View {
        HStack(spacing: 10) {
            // Selama pembukaan, maskot dan namanya digambar oleh OpeningView di atas layar ini.
            Mascot(mood: model.isBusy ? .reading : model.toast != nil ? .happy : .ready, gaze: gaze)
                .opacity(opening == nil ? 1 : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { targets.mascot = $0 }
            Wordmark()
                .accessibilityAddTraits(.isHeader)
                .opacity(opening == nil ? 1 : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { targets.wordmark = $0 }
            Spacer()
            NavigationLink(value: Route.summary(.now)) {
                Label { Text("Rekap") } icon: { StruffyGlyph(.report, size: 18) }
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Theme.machineEdge.opacity(0.55), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.18)))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
    }

    private func slip(_ report: MonthReport, isCurrent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            MonthHeader(report: report, isCurrent: isCurrent, destination: Route.summary(report.month),
                        isFirst: transactions.isEmpty, sweep: isCurrent ? sweeps : 0, gaze: $gaze)
            if transactions.isEmpty { FirstSteps() }
            ForEach(report.days, id: \.date) { day in
                DaySection(date: day.date, transactions: day.transactions) { Route.detail($0) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.ink)
        .background {
            // Struk teratas masih tersambung ke gulungan di dalam mesin, jadi kertasnya dipanjangkan ke atas.
            TornPaper(edges: isCurrent ? .bottom : [.top, .bottom])
                .fill(Theme.paper)
                .overlay { PaperCurl() }
                .shadow(color: Theme.slot.opacity(0.16), radius: 14, y: 6)
                .padding(.top, isCurrent ? -600 : 0)
        }
    }

    /// Urutan pembukaan. Tombol sudah bisa dipakai sejak mesinnya naik.
    private func open() async {
        if reduceMotion {
            unprinted = 0
            isOpening = false
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.25)) { opening = nil }
            return
        }
        // Sistem memudarkan layar pembukanya dulu. Maskot diam sebentar, supaya tidak terlihat dobel.
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(.spring(duration: 0.4, bounce: 0.4)) { opening = .greeting }
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.spring(duration: 0.5, bounce: 0.12)) { opening = .landing }
        try? await Task.sleep(for: .milliseconds(480))
        withAnimation(.easeOut(duration: 0.12)) { opening = nil }
        await feedPaper(Self.openingFeed, lines: 16)
        isOpening = false
    }

    /// Mengeluarkan kertas baris demi baris, tersendat seperti printer kasir.
    private func feedPaper(_ length: CGFloat, lines: Int, haptics: Bool = false) async {
        guard !reduceMotion else {
            unprinted = 0
            return
        }
        unprinted = length
        for line in 1...lines {
            try? await Task.sleep(for: .milliseconds(55))
            if Task.isCancelled { break }
            withAnimation(.linear(duration: 0.04)) { unprinted = length * (1 - CGFloat(line) / CGFloat(lines)) }
            if haptics { printedLines += 1 }
        }
        unprinted = 0
        if !Task.isCancelled { sweeps += 1 }
    }

    /// Kamera dari widget menunggu sampai tidak ada layar lain yang terbuka.
    private var canOpenCamera: Bool {
        model.wantsCamera && opening == nil && !isScanning && !model.isBusy && model.review == nil && model.message == nil
    }

    private var showsCamera: Bool {
        #if DEBUG
        if DemoData.isEnabled { return true }
        #endif
        return DocumentScannerView.isSupported
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            if let toast = model.toast, path.isEmpty {
                SavedToast(transaction: toast, batch: model.batch) {
                    model.toast = nil
                    path = [.detail(toast, isEditing: true)]
                }
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            CounterBar {
                if model.isBusy {
                    HStack(spacing: 12) {
                        ProgressView().tint(Theme.ink)
                        Text(busyText).font(.headline).foregroundStyle(Theme.ink)
                    }
                    .frame(minHeight: 54)
                } else {
                    captureButtons
                }
            }
        }
        .animation(.snappy, value: model.toast?.id)
    }

    private var busyText: String {
        if !model.isReading, model.waitingCount > 0 { return "\(model.waitingCount) struk lagi perlu dicek" }
        return model.pageCount > 1 ? "Membaca foto \(max(model.pageNumber, 1)) dari \(model.pageCount)…" : "Membaca gambar…"
    }

    @ViewBuilder private var captureButtons: some View {
        if showsCamera {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { scanButton; screenshotPicker("Screenshot").buttonStyle(SecondaryButtonStyle()) }
                VStack(spacing: 10) { scanButton; screenshotPicker("Screenshot").buttonStyle(SecondaryButtonStyle()) }
            }
        } else {
            screenshotPicker("Pilih screenshot").buttonStyle(PrimaryButtonStyle())
        }
    }

    private var scanButton: some View {
        Button { isScanning = true } label: {
            Label {
                Text(lastWasCamera && model.toast != nil ? "Foto lagi" : "Foto struk")
            } icon: {
                StruffyGlyph(.camera, size: 22)
            }
            .lineLimit(1)
        }
            .buttonStyle(PrimaryButtonStyle())
    }

    private func screenshotPicker(_ title: String) -> some View {
        PhotosPicker(selection: $pickedItem, matching: .images) {
            Label { Text(title) } icon: { StruffyGlyph(.screenshot, size: 22) }.lineLimit(1)
        }
            .accessibilityLabel("Pilih screenshot")
    }

    private func readScannedPages() {
        guard !scannedPages.isEmpty else { return }
        model.scan(scannedPages)
        scannedPages = []
        lastWasCamera = true
        Task { await model.readPages() }
    }

    private func readScreenshot(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = ImageLoader.cgImage(from: data)
        else {
            model.message = "Gambar tidak bisa dibuka. Coba pilih gambar lain."
            return
        }
        lastWasCamera = false
        await model.capture(image, kind: .screenshot)
    }
}
