import PhotosUI
import ReceiptKit
import SwiftData
import SwiftUI

struct HomeView: View {
    @Bindable var model: CaptureModel
    @Query(sort: [SortDescriptor(\Transaction.date, order: .reverse), SortDescriptor(\Transaction.createdAt, order: .reverse)])
    private var transactions: [Transaction]

    private enum Route: Hashable { case detail(Transaction), summary }

    @State private var path: [Route] = []
    @State private var isScanning = false
    @State private var scannedImage: CGImage?
    @State private var pickedItem: PhotosPickerItem?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section { monthCard }
                ForEach(days, id: \.date) { day in
                    Section(day.date.dayTitle) {
                        ForEach(day.transactions) { transaction in
                            NavigationLink(value: Route.detail(transaction)) { TransactionRow(transaction: transaction) }
                        }
                    }
                }
            }
            .overlay {
                if transactions.isEmpty {
                    Text("Belum ada catatan. Foto struk pertamamu.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
            }
            .navigationTitle("Struffy")
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .detail(let transaction): DetailView(transaction: transaction, model: model)
                case .summary: SummaryView()
                }
            }
        }
        // Hasil scan diproses setelah pemindai tertutup, supaya layar Cek hasil bisa langsung tampil.
        .fullScreenCover(isPresented: $isScanning, onDismiss: readScannedImage) {
            DocumentScannerView { image in
                scannedImage = image
                isScanning = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: Binding(get: { model.review }, set: { _ in })) { ReviewView(pending: $0, model: model) }
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await readScreenshot(item) }
        }
        .alert(
            "Transaksi yang sama sudah ada. Tetap simpan?",
            isPresented: Binding(get: { model.duplicate != nil }, set: { _ in })
        ) {
            Button("Simpan", action: model.saveDuplicate)
            Button("Batal", role: .cancel, action: model.discardDuplicate)
        }
        .alert(
            model.message ?? "",
            isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })
        ) {}
        .task(id: model.toast?.id) {
            guard model.toast != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { withAnimation { model.toast = nil } }
        }
    }

    private var monthCard: some View {
        let month = Calendar.jakarta.dateComponents([.year, .month], from: .now)
        let total = monthlySummary(transactions, month: month).reduce(0) { $0 + $1.amount }
        return NavigationLink(value: Route.summary) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pengeluaran \(Date.now.monthTitle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(Rupiah.format(total))
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("Lihat rekap").font(.subheadline).foregroundStyle(Theme.accent)
            }
            .padding(.vertical, 6)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if let toast = model.toast, path.isEmpty {
                SavedToast(transaction: toast) {
                    model.toast = nil
                    path = [.detail(toast)]
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            VStack(spacing: 10) {
                if model.isReading {
                    ProgressView("Membaca gambar…").frame(minHeight: 50)
                } else {
                    if DocumentScannerView.isSupported {
                        Button { isScanning = true } label: {
                            Label("Foto struk", systemImage: "camera").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.button)
                    }
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        Label("Pilih screenshot", systemImage: "photo").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
        .animation(.default, value: model.toast?.id)
    }

    private var days: [(date: Date, transactions: [Transaction])] {
        Dictionary(grouping: transactions, by: \.date)
            .map { (date: $0.key, transactions: $0.value) }
            .sorted { $0.date > $1.date }
    }

    private func readScannedImage() {
        guard let image = scannedImage else { return }
        scannedImage = nil
        Task { await model.capture(image, kind: .camera) }
    }

    private func readScreenshot(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = ImageLoader.cgImage(from: data)
        else {
            model.message = "Gambar tidak bisa dibuka. Coba pilih gambar lain."
            return
        }
        await model.capture(image, kind: .screenshot)
    }
}

private struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: Theme.icon(for: transaction.category))
                .foregroundStyle(Theme.accent)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.merchant).lineLimit(1)
                Text(transaction.category).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(Rupiah.format(transaction.spent)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
