import ReceiptKit
import SwiftUI

/// Isian transaksi untuk layar Cek hasil dan Detail. Alasan ragu tampil di bawah isian yang bersangkutan.
struct ReceiptForm: View {
    @Binding var draft: ReceiptDraft
    var reasons: [ReviewReason] = []

    var body: some View {
        Section {
            LabeledContent("Toko") {
                TextField(ReceiptDraft.unnamedMerchant, text: $draft.merchant)
                    .multilineTextAlignment(.trailing)
            }
            if reasons.contains(.unknownScreenshotSource) { warning("Aplikasi pembayaran tidak dikenali") }

            if let date = draft.date {
                DatePicker(
                    "Tanggal", selection: Binding(get: { date }, set: { draft.date = $0 }), displayedComponents: .date)
            } else {
                LabeledContent("Tanggal") {
                    Button("Pilih tanggal") { draft.date = Calendar.jakarta.startOfDay(for: .now) }
                }
            }
            if reasons.contains(.dateMissing) { warning("Tanggal tidak terbaca") }
            if reasons.contains(.dateInFuture) { warning("Tanggal di masa depan") }
        }

        Section {
            amountRow("Total", $draft.total).font(.headline)
            if reasons.contains(.totalMissing) { warning("Total tidak terbaca") }
            if let candidates {
                warning("Ada beberapa total: " + candidates.map(Rupiah.format).joined(separator: ", "))
                HStack {
                    ForEach(candidates, id: \.self) { value in
                        Button(Rupiah.format(value)) { draft.total = value }
                            .buttonStyle(.bordered)
                            .accessibilityHint("Pakai sebagai total")
                    }
                }
            }
            if draft.adminFee != nil { amountRow("Biaya admin", $draft.adminFee) }
            Picker("Kategori", selection: $draft.category) {
                ForEach(Categorizer.all, id: \.self) { Text($0) }
            }
        }
    }

    private var candidates: [Int]? {
        for case .totalAmbiguous(let values) in reasons { return values }
        return nil
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(.orange)
    }

    private func amountRow(_ title: String, _ amount: Binding<Int?>) -> some View {
        LabeledContent(title) {
            TextField("Rp0", text: Binding(
                get: { amount.wrappedValue.map(Rupiah.format) ?? "" },
                // Dibatasi 12 digit supaya tidak melewati batas Int saat dijumlahkan.
                set: { amount.wrappedValue = Int($0.filter(\.isASCII).filter(\.isNumber).prefix(12)) }
            ))
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .accessibilityLabel(title)
        }
    }
}
