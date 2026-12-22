import SwiftUI

/// Sobekan struk kecil: "Tersimpan", nama toko, dan nominalnya, dengan tombol Ubah.
struct SavedToast: View {
    let transaction: Transaction
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CategoryBadge(category: transaction.category)
            VStack(alignment: .leading, spacing: 2) {
                Label("Tersimpan", systemImage: "checkmark").font(.caption.bold()).foregroundStyle(Theme.palette.accent)
                Text("\(transaction.merchant) \(Rupiah.format(transaction.spent))")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Ubah", action: onEdit)
                .font(.subheadline.bold())
                .foregroundStyle(Theme.palette.accent)
                .frame(minWidth: 44, minHeight: 44)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .paper()
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
        .padding(.horizontal, 14)
    }
}
