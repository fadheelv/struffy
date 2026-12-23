import SwiftUI

struct DetailView: View {
    let transaction: Transaction
    let model: CaptureModel

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReceiptDraft
    @State private var problem: String?
    @FocusState private var focus: ReceiptForm.Field?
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
        ScrollView {
            VStack(spacing: 20) {
                if let photo = transaction.photoFilename {
                    ReceiptPhoto(filename: photo, maxHeight: 110).rotationEffect(.degrees(1.5))
                }
                VStack(alignment: .leading, spacing: 16) {
                    ReceiptForm(draft: $draft, focus: $focus)
                    DashedRule()
                    #if DEBUG
                    if !transaction.ocrLines.isEmpty {
                        OCRExportButton(lines: transaction.ocrLines, name: transaction.id.uuidString)
                    }
                    #endif
                    deleteButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 20)
                .paper()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
            .onTapGesture { focus = nil }
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if hasChanges || focus != nil {
                ReceiptFormBar(focus: $focus, save: save)
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.snappy, value: hasChanges || focus != nil)
        .counterScreen()
        .navigationTitle("Detail")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
    }

    private var hasChanges: Bool { draft != ReceiptDraft(transaction: transaction) }

    private var deleteButton: some View {
        Button(role: .destructive) { asksToDelete = true } label: {
            Label("Hapus transaksi", systemImage: "trash")
                .fontWeight(.medium)
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .confirmationDialog("Hapus transaksi ini?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Hapus", role: .destructive, action: delete)
            Button("Batal", role: .cancel) {}
        } message: {
            Text("Fotonya ikut terhapus dan tidak bisa dikembalikan.")
        }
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
