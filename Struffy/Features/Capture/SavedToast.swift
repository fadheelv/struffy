import SwiftUI

/// "Tersimpan: Toko A Rp7.500" dengan tombol Ubah.
struct SavedToast: View {
    let transaction: Transaction
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
            Text("Tersimpan: \(transaction.merchant) \(Rupiah.format(transaction.spent))")
                .font(.subheadline)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Ubah", action: onEdit).font(.subheadline.bold())
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal)
    }
}
