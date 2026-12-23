import ReceiptKit
import SwiftUI

/// Sobekan struk kecil: nama toko dan nominalnya, dicap "Tersimpan", dengan tombol Ubah.
struct SavedToast: View {
    let transaction: Transaction
    /// Ada kalau sobekan ini merangkum beberapa foto. Tombol Ubah tidak tampil, karena struknya lebih dari satu.
    var batch: CaptureModel.Batch?
    let onEdit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isStamped = false

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(batch.map(title) ?? transaction.merchant).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(Rupiah.format(batch?.spent ?? transaction.spent)).receiptTotal(size: 30).lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            stamp
            if batch == nil {
                Button("Ubah", action: onEdit)
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .paper()
        // Di mode gelap kertasnya sewarna struk di belakangnya, jadi tepinya digaris.
        .overlay(TornPaper(edges: [.top, .bottom]).stroke(Theme.rule.opacity(0.7)))
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
        .padding(.horizontal, 14)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isStamped)
        .task {
            // Kertasnya naik dulu, baru dicap.
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(350)) }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.35)) { isStamped = true }
        }
    }

    private func title(_ batch: CaptureModel.Batch) -> String {
        batch.saved == batch.count ? "\(batch.count) struk" : "\(batch.saved) dari \(batch.count) struk"
    }

    private var stamp: some View {
        Label("Tersimpan", systemImage: "checkmark")
            .font(.subheadline.weight(.heavy))
            .fixedSize()
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.accent, lineWidth: 2.5))
            .rotationEffect(.degrees(-7))
            .scaleEffect(isStamped ? 1 : 2.2)
            .opacity(isStamped ? 1 : 0)
    }
}
