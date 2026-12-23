import OSLog
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Dideklarasikan di Info.plist.
    static let struffyBackup = UTType(exportedAs: "com.fadhil.struffy.backup")
}

/// Cadangan, pemulihan, dan ekspor CSV.
struct DataView: View {
    @Query private var transactions: [Transaction]
    @Environment(\.modelContext) private var context
    @AppStorage("lastBackup") private var lastBackup = 0.0

    private struct Export: Identifiable {
        let url: URL
        let isBackup: Bool
        var id: URL { url }
    }

    @State private var export: Export?
    @State private var busyText: String?
    @State private var isPicking = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 16) {
                    Mascot(mood: busyText == nil ? .ready : .reading, height: 84)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(transactions.count) catatan").font(.title2.bold())
                        Text(status).font(.subheadline).foregroundStyle(Theme.fadedInk)
                    }
                }
                .accessibilityElement(children: .combine)
                section("Cadangkan", "Semua catatan dan foto masuk ke satu file. Simpan di iCloud Drive atau laptop, supaya tetap ada kalau iPhone ini hilang. Isinya bisa dibaca siapa pun yang punya filenya.") {
                    Button("Buat cadangan") { makeBackup() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(transactions.isEmpty)
                }
                section("Pulihkan", "Pilih file cadangan Struffy. Catatan yang sudah ada di sini tidak berubah.") {
                    Button("Pilih file cadangan") { isPicking = true }.buttonStyle(SecondaryButtonStyle())
                }
                section("Ekspor CSV", "Tabel untuk dibuka di Excel, Numbers, atau Google Sheets. Fotonya tidak ikut, jadi file ini bukan pengganti cadangan.") {
                    Button("Ekspor CSV") { makeCSV() }
                        .buttonStyle(SecondaryButtonStyle())
                        .opacity(transactions.isEmpty ? 0.5 : 1)
                        .disabled(transactions.isEmpty)
                }
            }
            .disabled(busyText != nil)
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 30)
            .paper()
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .counterScreen()
        .navigationTitle("Data kamu")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $export, onDismiss: ExportFolder.clear) { export in
            ActivityView(url: export.url) {
                if export.isBackup { lastBackup = Date.now.timeIntervalSince1970 }
            }
            .presentationDetents([.medium, .large])
        }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.struffyBackup]) { result in
            switch result {
            case .success(let file): restore(file)
            case .failure(let error): fail(error, "File tidak bisa dibuka. Coba pilih lagi.")
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {}
    }

    private var status: String {
        if let busyText { return busyText }
        guard lastBackup > 0 else { return "Belum pernah dicadangkan" }
        return "Cadangan terakhir: \(Date(timeIntervalSince1970: lastBackup).dayTitle)"
    }

    private func section(_ title: String, _ text: String, @ViewBuilder button: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DashedRule()
            Text(title).font(.headline).padding(.top, 8).accessibilityAddTraits(.isHeader)
            Text(text).font(.subheadline).foregroundStyle(Theme.fadedInk).fixedSize(horizontal: false, vertical: true)
            button().padding(.top, 4)
        }
    }

    private func makeBackup() {
        busyText = "Membuat cadangan…"
        Task {
            defer { busyText = nil }
            do {
                export = Export(url: try await Backup.create(from: context), isBackup: true)
            } catch { fail(error, "Cadangan gagal dibuat. Pastikan penyimpanan iPhone masih cukup, lalu coba lagi.") }
        }
    }

    private func makeCSV() {
        do {
            export = Export(url: try CSVExport.write(transactions), isBackup: false)
        } catch { fail(error, "File CSV gagal dibuat. Pastikan penyimpanan iPhone masih cukup, lalu coba lagi.") }
    }

    private func restore(_ file: URL) {
        busyText = "Memulihkan catatan…"
        Task {
            // File di luar aplikasi hanya bisa dibaca selama aksesnya dibuka.
            let isScoped = file.startAccessingSecurityScopedResource()
            defer {
                if isScoped { file.stopAccessingSecurityScopedResource() }
                busyText = nil
            }
            do {
                let result = try await Backup.restore(file, into: context)
                message = switch (result.added, result.existing) {
                case (0, 0): "File cadangan ini kosong."
                case (0, _): "Semua catatan di cadangan ini sudah ada."
                case (let added, 0): "\(added) catatan dipulihkan."
                case (let added, let existing): "\(added) catatan dipulihkan. \(existing) lainnya sudah ada."
                }
            } catch Backup.Failure.tooNew {
                message = "Cadangan ini dibuat oleh Struffy yang lebih baru. Perbarui Struffy, lalu coba lagi."
            } catch Backup.Failure.damaged {
                message = "File ini rusak atau bukan cadangan Struffy. Catatanmu tidak berubah."
            } catch { fail(error, "Cadangan gagal dipulihkan. Catatanmu tidak berubah.") }
        }
    }

    private func fail(_ error: Error, _ text: String) {
        Logger(subsystem: "com.fadhil.struffy", category: "backup").error("\(error)")
        message = text
    }
}

/// Lembar bagikan bawaan iOS. `ShareLink` tidak memberi tahu apakah filenya jadi disimpan,
/// padahal tanggal cadangan terakhir tidak boleh berubah kalau pengguna membatalkan.
private struct ActivityView: UIViewControllerRepresentable {
    let url: URL
    let onComplete: () -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        // Menyalin belum berarti tersimpan, jadi tidak ditawarkan.
        controller.excludedActivityTypes = [.copyToPasteboard]
        controller.completionWithItemsHandler = { _, completed, _, _ in if completed { onComplete() } }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
