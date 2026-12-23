import ReceiptKit
import SwiftUI

/// Isian transaksi di atas kertas, untuk layar Cek hasil dan Detail.
/// Isian yang ragu diberi stabilo, dan alasannya tampil tepat di bawahnya.
struct ReceiptForm: View {
    enum Field { case total, merchant, adminFee }

    @Binding var draft: ReceiptDraft
    var reasons: [ReviewReason] = []
    /// Dipegang layarnya, supaya tombol di bawah tahu kapan keyboard terbuka.
    let focus: FocusState<Field?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            total
            DashedRule()
            merchant
            date
            if draft.adminFee != nil {
                row("Biaya admin") { amountField("Biaya admin", $draft.adminFee).focused(focus, equals: .adminFee).multilineTextAlignment(.trailing) }
            }
            DashedRule()
            category
        }
        // Memilih tanggal atau kategori berarti mengetiknya sudah selesai.
        .onChange(of: draft.category) { focus.wrappedValue = nil }
        .onChange(of: draft.date) { focus.wrappedValue = nil }
    }

    // MARK: Isian

    private var total: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Total").font(.subheadline.weight(.medium)).foregroundStyle(Theme.fadedInk)
            amountField("Total", $draft.total, placeholder: "Isi total")
                .focused(focus, equals: .total)
                .receiptTotal(size: 76)
                .minimumScaleFactor(0.5)
                .highlighted(draft.total == nil && isTotalDoubtful)
            if reasons.contains(.totalMissing), draft.total == nil { warning("Total tidak terbaca") }
            if let candidates {
                warning("Ada beberapa total di struk ini. Pilih yang benar.")
                FlowLayout {
                    ForEach(candidates, id: \.self) { value in
                        ChoiceChip(isSelected: draft.total == value) {
                            draft.total = value
                            focus.wrappedValue = nil
                        } label: {
                            Text(Rupiah.format(value)).monospacedDigit()
                        }
                        .accessibilityHint("Pakai sebagai total")
                    }
                }
            }
        }
    }

    private var merchant: some View {
        VStack(alignment: .leading, spacing: 8) {
            row("Toko") {
                TextField(ReceiptDraft.unnamedMerchant, text: $draft.merchant, prompt: prompt(ReceiptDraft.unnamedMerchant))
                    .focused(focus, equals: .merchant)
                    .submitLabel(.done)
                    .accessibilityLabel("Toko")
                    .multilineTextAlignment(.trailing)
            }
            if reasons.contains(.unknownScreenshotSource) { warning("Aplikasi pembayaran tidak dikenali") }
        }
    }

    private var date: some View {
        VStack(alignment: .leading, spacing: 8) {
            row("Tanggal") {
                if let date = draft.date {
                    DatePicker(
                        "Tanggal", selection: Binding(get: { date }, set: { draft.date = $0 }), displayedComponents: .date)
                        .labelsHidden()
                } else {
                    Button("Pilih tanggal") { draft.date = Calendar.jakarta.startOfDay(for: .now) }
                        .fontWeight(.semibold)
                        .frame(minHeight: 34)
                        .highlighted(true)
                }
            }
            if reasons.contains(.dateMissing), draft.date == nil { warning("Tanggal tidak terbaca") }
            if reasons.contains(.dateInFuture), let date = draft.date, date > .now { warning("Tanggal di masa depan") }
        }
    }

    private var category: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Kategori").foregroundStyle(Theme.fadedInk)
            FlowLayout {
                ForEach(Categorizer.all, id: \.self) { name in
                    ChoiceChip(isSelected: draft.category == name, color: Theme.color(for: name)) {
                        draft.category = name
                    } label: {
                        Label(name, systemImage: Theme.icon(for: name))
                    }
                }
            }
        }
    }

    // MARK: Bagian

    private var isTotalDoubtful: Bool { reasons.contains(.totalMissing) || candidates != nil }

    private var candidates: [Int]? {
        for case .totalAmbiguous(let values) in reasons { return values }
        return nil
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "highlighter")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.warning)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 16) {
            Text(title).foregroundStyle(Theme.fadedInk).accessibilityHidden(true)
            Spacer(minLength: 0)
            content().fontWeight(.medium)
        }
        .frame(minHeight: 36)
    }

    private func prompt(_ text: String) -> Text { Text(text).foregroundStyle(Theme.fadedInk) }

    private func amountField(_ title: String, _ amount: Binding<Int?>, placeholder: String = "Rp0") -> some View {
        TextField(title, text: Binding(
            get: { amount.wrappedValue.map(Rupiah.format) ?? "" },
            // Dibatasi 12 digit supaya tidak melewati batas Int saat dijumlahkan.
            set: { amount.wrappedValue = Int($0.filter(\.isASCII).filter(\.isNumber).prefix(12)) }
        ), prompt: prompt(placeholder))
        .accessibilityLabel(title)
        .keyboardType(.numberPad)
    }
}

/// Tombol bawah untuk layar yang memakai `ReceiptForm`. Papan angka iPhone tidak punya tombol Return,
/// jadi selama mengetik tombolnya menjadi Selesai. Simpan kembali setelah semua isian terlihat lagi.
struct ReceiptFormBar: View {
    let focus: FocusState<ReceiptForm.Field?>.Binding
    let save: () -> Void

    var body: some View {
        CounterBar {
            if focus.wrappedValue != nil {
                Button("Selesai") { focus.wrappedValue = nil }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Simpan", action: save).buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

private struct ChoiceChip<Label: View>: View {
    let isSelected: Bool
    var color: Color = Theme.ink
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(isSelected ? (color == Theme.ink ? Theme.paper : .white) : Theme.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background { if isSelected { Capsule().fill(color) } }
                .overlay { if !isSelected { Capsule().stroke(Theme.fadedInk.opacity(0.6)) } }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected) { _, new in new }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension View {
    /// Coretan stabilo di belakang isian yang perlu dicek.
    func highlighted(_ isOn: Bool) -> some View {
        background {
            if isOn {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.highlighter)
                    .padding(.horizontal, -8)
                    .padding(.vertical, 2)
                    .rotationEffect(.degrees(-0.7))
            }
        }
    }
}
