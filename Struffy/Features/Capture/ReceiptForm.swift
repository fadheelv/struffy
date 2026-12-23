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

    @ScaledMetric(relativeTo: .caption) private var tileWidth: CGFloat = 92

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            total
            DashedRule()
            merchant
            date
            if draft.adminFee != nil {
                row("Biaya admin") {
                    AmountField(title: "Biaya admin", placeholder: "Rp0", style: .row, amount: $draft.adminFee)
                        .focused(focus, equals: .adminFee)
                }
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
            Text(draft.adminFee == nil ? "Total" : "Total sebelum biaya admin")
                .font(.subheadline.weight(.medium)).foregroundStyle(Theme.fadedInk)
            AmountField(title: "Total", placeholder: "Isi total", style: .total, amount: $draft.total)
                .focused(focus, equals: .total)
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
            if reasons.contains(.possibleTopUp) { warning("Ini mungkin isi saldo. Kalau saldonya milikmu, jangan disimpan.") }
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
            // Tiga kolom supaya keenam pilihan terlihat sekaligus. Dengan teks besar kolomnya berkurang sendiri.
            TileGrid(minimumWidth: tileWidth) {
                ForEach(Categorizer.all, id: \.self) { name in
                    CategoryTile(name: name, isSelected: draft.category == name) { draft.category = name }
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

/// Petak dengan ukuran yang selalu sama. LazyVGrid hanya menyamakan lebarnya,
/// jadi satu nama yang turun ke baris kedua membuat petaknya lebih tinggi dari yang lain.
private struct TileGrid: Layout {
    let minimumWidth: CGFloat
    var spacing: CGFloat = 7

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
        let (columns, tile) = tiles(in: width, subviews)
        let rows = CGFloat((subviews.count + columns - 1) / columns)
        return CGSize(width: width, height: rows * tile.height + max(rows - 1, 0) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (columns, tile) = tiles(in: bounds.width, subviews)
        for (index, subview) in subviews.enumerated() {
            let origin = CGPoint(
                x: bounds.minX + CGFloat(index % columns) * (tile.width + spacing),
                y: bounds.minY + CGFloat(index / columns) * (tile.height + spacing))
            subview.place(at: origin, proposal: ProposedViewSize(tile))
        }
    }

    private func tiles(in width: CGFloat, _ subviews: Subviews) -> (columns: Int, size: CGSize) {
        let columns = max(Int((width + spacing) / (minimumWidth + spacing)), 1)
        let tileWidth = max((width - CGFloat(columns - 1) * spacing) / CGFloat(columns), 0)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: tileWidth, height: nil)).height }.max() ?? 0
        return (columns, CGSize(width: tileWidth, height: height))
    }
}

private struct CategoryTile: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        Button(action: action) {
            VStack(spacing: 5) {
                StruffyGlyph(StruffyIcon(category: name), size: 26)
                Text(name).font(.caption.weight(.semibold)).tracking(-0.2).multilineTextAlignment(.center)
            }
            .foregroundStyle(isSelected ? .white : Theme.ink)
            .padding(.horizontal, 2)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 66, maxHeight: .infinity)
            .background { if isSelected { shape.fill(Theme.color(for: name)) } }
            .overlay { if !isSelected { shape.stroke(Theme.fadedInk.opacity(0.6)) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected) { _, new in new }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
