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
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Theme.slot, in: Circle())
                                // Setengah di luar foto, supaya tidak menutupi angka di struknya.
                                .offset(x: 12, y: -12)
                        }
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
