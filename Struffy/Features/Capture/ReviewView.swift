import ReceiptKit
import SwiftUI

/// Layar Cek hasil: foto di atas, isian di bawah.
struct ReviewView: View {
    let pending: CaptureModel.Pending
    let model: CaptureModel

    @State private var draft: ReceiptDraft
    @State private var problem: String?
    @State private var asksAboutDuplicate = false

    init(pending: CaptureModel.Pending, model: CaptureModel) {
        self.pending = pending
        self.model = model
        _draft = State(initialValue: ReceiptDraft(fields: pending.fields, category: pending.category))
    }

    var body: some View {
        NavigationStack {
            Form {
                if pending.isDuplicate {
                    Label("Transaksi yang sama sudah tercatat. Simpan hanya kalau ini pembayaran lain.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
                Section { ReceiptPhoto(filename: pending.photoFilename) }
                ReceiptForm(draft: $draft, reasons: pending.reasons)
            }
            .navigationTitle("Cek hasil")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Batal", action: model.cancelReview) }
                ToolbarItem(placement: .confirmationAction) { Button("Simpan") { save() } }
            }
            .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
            .alert("Transaksi yang sama sudah ada. Tetap simpan?", isPresented: $asksAboutDuplicate) {
                Button("Simpan") { save(allowDuplicate: true) }
                Button("Batal", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled()
    }

    private func save(allowDuplicate: Bool = false) {
        problem = draft.problem()
        guard problem == nil else { return }
        do {
            if try model.finishReview(draft, allowDuplicate: allowDuplicate) == .duplicate { asksAboutDuplicate = true }
        } catch {
            problem = "Transaksi tidak bisa disimpan. Coba lagi."
        }
    }
}
