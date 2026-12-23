import ReceiptKit
import SwiftUI

/// Satu transaksi sebagai struk. Isiannya baru muncul setelah Ubah ditekan, karena layar ini lebih sering dibaca daripada diubah.
struct DetailView: View {
    let transaction: Transaction
    let model: CaptureModel

    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReceiptDraft
    @State private var problem: String?
    @FocusState private var focus: ReceiptForm.Field?
    @State private var asksToDelete = false
    @State private var isDeleted = false
    @State private var isEditing: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    init(transaction: Transaction, model: CaptureModel, isEditing: Bool = false) {
        self.transaction = transaction
        self.model = model
        _draft = State(initialValue: ReceiptDraft(transaction: transaction))
        _isEditing = State(initialValue: isEditing)
    }

    var body: some View {
        // Setelah dihapus, data transaksi tidak boleh dibaca lagi selama layar ini menutup.
        if isDeleted { Color.clear } else { screen }
    }

    private var screen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isEditing {
                    ReceiptForm(draft: $draft, focus: $focus)
                    DashedRule()
                    deleteButton
                } else {
                    receipt
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 26)
            .padding(.bottom, 24)
            .paper()
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
            .onTapGesture { focus = nil }
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isEditing {
                ReceiptFormBar(focus: $focus, save: save).transition(.move(edge: .bottom))
            }
        }
        .counterScreen()
        .navigationTitle(isEditing ? "Ubah" : "Detail")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isEditing)
        .toolbar {
            if isEditing {
                ToolbarItem(placement: .cancellationAction) { Button("Batal", action: cancel) }
            } else {
                ToolbarItem(placement: .primaryAction) { Button("Ubah") { withAnimation(.snappy) { isEditing = true } } }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
    }

    // MARK: Struk

    @ViewBuilder private var receipt: some View {
        HStack(spacing: 14) {
            CategoryBadge(category: transaction.category)
            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.merchant).font(.title2.bold())
                Text(transaction.date.fullTitle).font(.subheadline).foregroundStyle(Theme.fadedInk)
            }
        }
        .accessibilityElement(children: .combine)
        DashedRule()
        VStack(alignment: .leading, spacing: 4) {
            Text("Total").font(.subheadline.weight(.medium)).foregroundStyle(Theme.fadedInk)
            Text(Rupiah.format(transaction.spent)).receiptTotal(size: 84).lineLimit(1).minimumScaleFactor(0.5)
        }
        .accessibilityElement(children: .combine)
        if let fee = transaction.adminFee {
            fact("Harga") { Text(Rupiah.format(transaction.total)).monospacedDigit() }
            fact("Biaya admin") { Text(Rupiah.format(fee)).monospacedDigit() }
        }
        DashedRule()
        fact("Kategori") { categoryMenu }
        fact("Dicatat dari") { Text(Theme.sourceName(transaction.source) ?? paperOrScreenshot) }
        if let photo = transaction.photoFilename {
            DashedRule()
            Group {
                if let printed {
                    PrintedReceiptCard(receipt: printed, merchant: transaction.merchant, total: transaction.total, photo: photo)
                } else {
                    ReceiptPhoto(filename: photo, maxHeight: 280)
                }
            }
            .padding(.vertical, 12)
            #if DEBUG
            .modifier(OCRExportMenu(lines: transaction.ocrLines, name: transaction.id.uuidString))
            #endif
        }
    }

    private var printed: PrintedReceipt? {
        guard let receipt = PrintedReceipt(lines: transaction.ocrLines, total: transaction.total) else { return nil }
        // Struk kertas yang dipilih dari galeri tercatat sebagai screenshot, atau sebagai bank dan dompet yang dipakai membayar.
        // Bukti bayar sungguhan tidak punya daftar barang, jadi satu baris saja belum cukup.
        let isPaper = transaction.source == PaymentSource.paperReceipt.rawValue
        return isPaper || receipt.items.count > 1 ? receipt : nil
    }

    private var paperOrScreenshot: String {
        transaction.source == PaymentSource.paperReceipt.rawValue || printed != nil ? "Struk kertas" : "Screenshot"
    }

    /// Bisa diganti tanpa membuka isian.
    private var categoryMenu: some View {
        Menu {
            Picker("Kategori", selection: Binding(get: { transaction.category }, set: change)) {
                ForEach(Categorizer.all, id: \.self) { Text($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(transaction.category)
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(Theme.accent)
            .frame(minHeight: 44)
        }
        .accessibilityLabel("Kategori, \(transaction.category)")
    }

    private func fact(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        // Di ukuran teks besar isinya pindah ke bawah judulnya, supaya tidak terpotong.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            Text(title).foregroundStyle(Theme.fadedInk)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            value().fontWeight(.medium)
        }
        .frame(minHeight: 32)
    }

    // MARK: Tindakan

    private func change(category: String) {
        draft.category = category
        do {
            try model.update(transaction, with: draft)
        } catch {
            draft = ReceiptDraft(transaction: transaction)
            problem = "Perubahan tidak bisa disimpan. Coba lagi."
        }
    }

    private func cancel() {
        focus = nil
        draft = ReceiptDraft(transaction: transaction)
        withAnimation(.snappy) { isEditing = false }
    }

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
            withAnimation(.snappy) { isEditing = false }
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
/// Tekan lama foto struk untuk membagikan baris OCR asli sebagai .txt, bahan fixture.
private struct OCRExportMenu: ViewModifier {
    let lines: [String]
    let name: String
    @State private var file: URL?

    func body(content: Content) -> some View {
        content
            .contextMenu {
                if let file { ShareLink("Ekspor teks OCR", item: file) }
            }
            .task {
                guard !lines.isEmpty else { return }
                let url = URL.temporaryDirectory.appendingPathComponent(name + ".txt")
                if (try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)) != nil {
                    file = url
                }
            }
    }
}
#endif
