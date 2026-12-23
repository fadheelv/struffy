import SwiftUI

/// Pembukaan aplikasi. Bingkai pertamanya sama persis dengan layar pembuka sistem (maskot di tengah latar biru),
/// lalu badan mesinnya naik jadi bagian atas Beranda dan maskotnya pindah ke tempatnya.
/// Tidak menunggu apa pun: Beranda sudah siap di belakangnya.
struct OpeningView: View {
    enum Step { case launch, greeting, landing }

    /// Tempat mendarat di Beranda, dalam koordinat layar.
    struct Targets: Equatable {
        var mascot = CGRect.zero
        var wordmark = CGRect.zero
        var slot: CGFloat = 0
    }

    let step: Step
    let targets: Targets

    static let mascotHeight: CGFloat = 160
    private let wordmarkSize: CGFloat = 52

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let landed = step == .landing
            ZStack(alignment: .top) {
                PrinterBody()
                    .overlay { Theme.top.opacity(step == .launch ? 1 : 0) }
                    .frame(height: landed ? PrinterBody.height : size.height + 120)
                    .offset(y: landed ? targets.slot + PrinterBody.lip - PrinterBody.height : -60)
                PrinterSlot()
                    .padding(.horizontal, 16)
                    .opacity(landed ? 1 : 0)
                    .position(x: center.x, y: landed ? targets.slot : size.height)
                Mascot(mood: step == .greeting ? .happy : .ready, height: Self.mascotHeight)
                    .scaleEffect(landed ? targets.mascot.height / Self.mascotHeight : 1)
                    .position(landed ? targets.mascot.center : center)
                    // Maskot berangkat lebih dulu, supaya tidak bertabrakan dengan tulisannya di jalan.
                    .animation(landed ? .spring(duration: 0.36, bounce: 0.12) : .spring(duration: 0.4, bounce: 0.4), value: step)
                Wordmark(size: wordmarkSize)
                    .scaleEffect(landed ? Wordmark.headerSize / wordmarkSize : 1)
                    .opacity(step == .launch ? 0 : 1)
                    .position(landed ? targets.wordmark.center
                        : CGPoint(x: center.x, y: center.y + (step == .launch ? 100 : 124)))
                    .animation(landed ? .spring(duration: 0.38, bounce: 0.1).delay(0.09) : .spring(duration: 0.4, bounce: 0.4), value: step)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
