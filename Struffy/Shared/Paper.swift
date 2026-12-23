import SwiftUI

/// Kertas dengan tepi sobek bergerigi di atas, bawah, atau keduanya.
struct TornPaper: Shape {
    var edges: Edge.Set = .bottom
    var tooth: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        // Lebar gigi dibulatkan supaya selalu pas dari tepi ke tepi.
        let count = max(Int((rect.width / (tooth * 2)).rounded()), 1)
        let step = rect.width / CGFloat(count)
        let top = edges.contains(.top), bottom = edges.contains(.bottom)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + (top ? tooth : 0)))
        if top {
            for index in 0..<count {
                let x = rect.minX + CGFloat(index) * step
                path.addLine(to: CGPoint(x: x + step / 2, y: rect.minY))
                path.addLine(to: CGPoint(x: x + step, y: rect.minY + tooth))
            }
        } else {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - (bottom ? tooth : 0)))
        if bottom {
            for index in 0..<count {
                let x = rect.maxX - CGFloat(index) * step
                path.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
                path.addLine(to: CGPoint(x: x - step, y: rect.maxY - tooth))
            }
        } else {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

/// Lengkung halus kertas gulungan: tepinya sedikit lebih gelap dari tengahnya.
struct PaperCurl: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Theme.slot.opacity(0.09), location: 0), .init(color: .clear, location: 0.07),
            .init(color: .clear, location: 0.93), .init(color: Theme.slot.opacity(0.09), location: 1),
        ], startPoint: .leading, endPoint: .trailing)
        .padding(.bottom, 7)
        .allowsHitTesting(false)
    }
}

/// Garis putus-putus pemisah di struk.
struct DashedRule: View {
    var body: some View {
        Line()
            .stroke(Theme.rule, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .frame(height: 1.5)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// Celah mesin struk. Kertas keluar dari tepi bawahnya.
struct PrinterSlot: View {
    var body: some View {
        Capsule()
            .fill(Theme.slot.shadow(.inner(color: .black.opacity(0.6), radius: 3, y: 3)))
            .overlay(Capsule().strokeBorder(
                LinearGradient(colors: [.black.opacity(0.35), .white.opacity(0.35)], startPoint: .top, endPoint: .bottom)))
            .frame(height: 18)
            .accessibilityHidden(true)
    }
}

/// Lampu mesin. Hijau saat siap, kuning berkedip selama gambar dibaca.
struct PrinterLight: View {
    var isBusy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = isBusy ? Color(red: 1, green: 0.84, blue: 0.35) : Color(red: 0.45, green: 1, blue: 0.75)
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .shadow(color: color, radius: 5)
            .phaseAnimator(isBusy && !reduceMotion ? [1, 0.2] : [1]) { light, opacity in
                light.opacity(opacity)
            } animation: { _ in .easeInOut(duration: 0.35) }
            .accessibilityHidden(true)
    }
}

/// Badan mesin struk yang memenuhi bagian atas layar, sampai ke belakang jam.
struct PrinterBody: View {
    var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
        shape
            .fill(LinearGradient(colors: [Theme.machineLight, Theme.machine], startPoint: .topLeading, endPoint: .bottom))
            .overlay {
                // Pantulan cahaya miring, supaya permukaannya terbaca sebagai benda.
                LinearGradient(stops: [
                    .init(color: .white.opacity(0), location: 0.3), .init(color: .white.opacity(0.13), location: 0.31),
                    .init(color: .white.opacity(0.03), location: 0.52), .init(color: .white.opacity(0), location: 0.53),
                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(shape)
            }
            .overlay(shape.strokeBorder(
                LinearGradient(colors: [.clear, .white.opacity(0.3)], startPoint: .center, endPoint: .bottom), lineWidth: 1))
            .background(shape.fill(Theme.machineEdge).offset(y: 6))
            .compositingGroup()
            .shadow(color: Theme.slot.opacity(0.35), radius: 16, y: 10)
            .ignoresSafeArea(edges: .top)
            .accessibilityHidden(true)
    }
}

/// Tombol selebar layar untuk tindakan utama.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                Capsule()
                    .fill(Theme.button.gradient.shadow(.inner(color: .white.opacity(0.35), radius: 1, y: 1.5)))
                    .shadow(color: Theme.button.opacity(configuration.isPressed ? 0.15 : 0.35), radius: 10, y: 5)
            }
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Tombol kedua, seputih kertas.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.paper, in: Capsule())
            .overlay(Capsule().stroke(Theme.rule))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Bar tindakan di bawah layar, warnanya menyatu dengan ujung gradasi.
struct CounterBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity)
            .background(Theme.bottom.ignoresSafeArea())
    }
}

/// Latar layar. Warna atasnya rata dulu supaya menyatu dengan bar navigasi, baru bergradasi.
struct CounterBackground: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Theme.top, location: 0.14),
            .init(color: Theme.middle, location: 0.55),
            .init(color: Theme.bottom, location: 0.88),
        ], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea()
    }
}

private struct CounterScreen: ViewModifier {
    @Environment(\.self) private var environment

    func body(content: Content) -> some View {
        // Bar dipaksa gelap supaya teksnya putih. Warnanya dikunci dulu, supaya tidak ikut berubah.
        let top = Color(Theme.top.resolve(in: environment))
        content
            .background(CounterBackground())
            .toolbarBackground(top, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

extension View {
    /// Layar bergaya meja kasir: latar bergradasi dengan bar navigasi yang menyatu.
    func counterScreen() -> some View {
        modifier(CounterScreen())
    }

    func paper(_ color: Color = Theme.paper, torn edges: Edge.Set = [.top, .bottom]) -> some View {
        foregroundStyle(Theme.ink)
            .background(color, in: TornPaper(edges: edges))
    }
}
