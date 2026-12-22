import SwiftUI

struct DetailView: View {
    let transaction: Transaction
    let model: CaptureModel

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReceiptDraft
    @State private var problem: String?
    @State private var asksToDelete = false
    @State private var isDeleted = false

    init(transaction: Transaction, model: CaptureModel) {
        self.transaction = transaction
        self.model = model
        _draft = State(initialValue: ReceiptDraft(transaction: transaction))
    }

    var body: some View {
        // Setelah dihapus, data transaksi tidak boleh dibaca lagi selama layar ini menutup.
        if isDeleted { Color.clear } else { form }
    }

    private var form: some View {
        Form {
            if let photo = transaction.photoFilename {
                Section { ReceiptPhoto(filename: photo) }
            }
            ReceiptForm(draft: $draft)
            #if DEBUG
            if !transaction.ocrLines.isEmpty {
                Section { OCRExportButton(lines: transaction.ocrLines, name: transaction.id.uuidString) }
            }
            #endif
            Section {
                Button("Hapus", role: .destructive) { asksToDelete = true }
                    .confirmationDialog("Hapus transaksi ini?", isPresented: $asksToDelete, titleVisibility: .visible) {
                        Button("Hapus", role: .destructive, action: delete)
                        Button("Batal", role: .cancel) {}
                    } message: {
                        Text("Fotonya ikut terhapus dan tidak bisa dikembalikan.")
                    }
            }
        }
        .navigationTitle("Detail")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Simpan", action: save).disabled(draft == ReceiptDraft(transaction: transaction))
            }
        }
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
    }

    private func save() {
        problem = draft.problem()
        guard problem == nil else { return }
        do {
            try model.update(transaction, with: draft)
            dismiss()
        } catch {
            problem = "Perubahan tidak bisa disimpan. Coba lagi."
        }
    }

    private func delete() {
        isDeleted = true
        do {
            try model.delete(transaction)
            dismiss()
        } catch {
            isDeleted = false
            problem = "Transaksi tidak bisa dihapus. Coba lagi."
        }
    }
}

#if DEBUG
/// Membagikan baris OCR asli sebagai .txt untuk dijadikan fixture.
private struct OCRExportButton: View {
    let lines: [String]
    let name: String
    @State private var file: URL?

    var body: some View {
        Group {
            if let file {
                ShareLink("Ekspor teks OCR", item: file)
            } else {
                Text("Teks OCR belum siap").foregroundStyle(.secondary)
            }
        }
        .task {
            let url = URL.temporaryDirectory.appendingPathComponent(name + ".txt")
            if (try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)) != nil {
                file = url
            }
        }
    }
}
#endif
