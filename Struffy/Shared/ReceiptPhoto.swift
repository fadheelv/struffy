import SwiftUI

/// Foto struk yang bisa diketuk untuk dilihat besar.
struct ReceiptPhoto: View {
    let filename: String
    @State private var image: UIImage?
    @State private var isZoomed = false

    var body: some View {
        Group {
            if let image {
                Button { isZoomed = true } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 260)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto struk")
                .accessibilityHint("Ketuk untuk memperbesar")
                .fullScreenCover(isPresented: $isZoomed) { ZoomedPhoto(image: image) }
            } else {
                Label("Foto tidak ditemukan", systemImage: "photo")
                    .foregroundStyle(.secondary)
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
