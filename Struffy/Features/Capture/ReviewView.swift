import ReceiptKit
import SwiftUI

/// Layar Cek hasil: foto di atas, isian di salinan kertas kuning di bawahnya.
/// Kertasnya baru jadi putih setelah tercatat.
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
            ScrollView {
                VStack(spacing: 20) {
                    ReceiptPhoto(filename: pending.photoFilename).rotationEffect(.degrees(-1.5))
                    VStack(alignment: .leading, spacing: 16) {
                        if pending.isDuplicate {
                            Label("Transaksi yang sama sudah tercatat. Simpan hanya kalau ini pembayaran lain.",
                                  systemImage: "highlighter")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.warning)
                        }
                        ReceiptForm(draft: $draft, reasons: pending.reasons)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 28)
                    .paper(Theme.draftPaper)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CounterBar { Button("Simpan") { save() }.buttonStyle(PrimaryButtonStyle()) }
            }
            .counterScreen()
            .navigationTitle("Cek hasil")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Batal", action: model.cancelReview).tint(Theme.palette.onTop) }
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
