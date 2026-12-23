import ReceiptKit
import SwiftUI

/// Foto struk yang bisa diketuk untuk dilihat besar.
struct ReceiptPhoto: View {
    let filename: String
    var maxHeight: CGFloat = 220
    @State private var image: UIImage?
    @State private var isZoomed = false

    var body: some View {
        Group {
            if let image {
                Button { isZoomed = true } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(alignment: .topTrailing) { ZoomBadge() }
                        .frame(maxHeight: maxHeight)
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto struk")
                .accessibilityHint("Ketuk untuk memperbesar")
                .fullScreenCover(isPresented: $isZoomed) { ZoomedPhoto(image: image) }
            } else {
                Label("Foto tidak ditemukan", systemImage: "photo")
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .onAppear { image = UIImage(contentsOfFile: PhotoStore.url(for: filename).path) }
    }
}

/// Struk digital dengan huruf mesin kasir. Diketuk untuk membuka foto aslinya.
/// Tanpa `receipt`, isinya hanya data transaksi yang sudah dicek pengguna.
struct PrintedReceiptCard: View {
    let receipt: PrintedReceipt?
    let transaction: Transaction
    let photo: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var size = 13.5
    @State private var image: UIImage?
    @State private var isZoomed = false

    var body: some View {
        Button { isZoomed = image != nil } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(transaction.merchant.uppercased())
                if let receipt {
                    rows(receipt.items).padding(.top, 12)
                } else {
                    Text(transaction.date.fullTitle)
                }
                Line().stroke(style: StrokeStyle(lineWidth: 1.2, dash: [6, 3])).frame(height: 1.2).padding(.vertical, 5)
                if let receipt, !receipt.extras.isEmpty {
                    row(.init(name: "SUBTOTAL", amount: receipt.items.reduce(0) { $0 + $1.amount }))
                    rows(receipt.extras)
                }
                if let fee = transaction.adminFee {
                    row(.init(name: "HARGA", amount: transaction.total))
                    row(.init(name: "BIAYA ADMIN", amount: fee))
                }
                row(.init(name: "TOTAL", amount: transaction.spent)).font(typewriter(.bold))
                if receipt == nil, image != nil {
                    Text(Theme.sourceName(transaction.source) == nil
                        ? "Rincian barang tidak terbaca lengkap. Ketuk untuk melihat foto asli." : "Ketuk untuk melihat foto asli.")
                        .padding(.top, 12)
                }
            }
            .font(typewriter(.medium))
            .foregroundStyle(.black)
            .padding(20)
            .background {
                RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.97)).shadow(color: .black.opacity(0.25), radius: 10, y: 5)
            }
            .overlay(alignment: .topTrailing) { if image != nil { ZoomBadge() } }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Ketuk untuk melihat foto asli")
        .fullScreenCover(isPresented: $isZoomed) { if let image { ZoomedPhoto(image: image) } }
        .onAppear { image = UIImage(contentsOfFile: PhotoStore.url(for: photo).path) }
    }

    /// Lewat UIFont, karena `fontDesign` membulat milik aplikasi mengganti desain font sistem biasa.
    private func typewriter(_ weight: UIFont.Weight) -> Font { Font(UIFont.monospacedSystemFont(ofSize: size, weight: weight)) }

    private func rows(_ rows: [PrintedReceipt.Row]) -> some View {
        VStack(spacing: 6) { ForEach(rows.indices, id: \.self) { row(rows[$0]) } }
    }

    private func row(_ row: PrintedReceipt.Row) -> some View {
        // Di ukuran teks besar harganya pindah ke bawah nama barang, supaya namanya tidak terjepit.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return layout {
            Text(row.name).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                if let quantity = row.quantity { Text("\(quantity)") }
                Text(Rupiah.format(row.amount).replacingOccurrences(of: "Rp", with: "")).frame(minWidth: 60, alignment: .trailing)
            }
            .fixedSize()
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

private struct ZoomBadge: View {
    var body: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(Theme.slot, in: Circle())
            // Setengah di luar kertas, supaya tidak menutupi angka di struknya.
            .offset(x: 12, y: -12)
    }
}

private struct ZoomedPhoto: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZoomableImage(image: image)
                .ignoresSafeArea(edges: .bottom)
                .background(.black)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Tutup") { dismiss() } }
                }
        }
    }
}

private struct ZoomableImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFit
        view.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            view.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            view.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            view.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            view.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
        scroll.maximumZoomScale = 6
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delegate = context.coordinator
        context.coordinator.view = view
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var view: UIView?
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
    }
}
