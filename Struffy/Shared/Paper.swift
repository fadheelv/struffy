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

/// Celah mesin struk. Kertas keluar dari tepi bawahnya, dan lampunya berkedip selama gambar dibaca.
struct PrinterSlot: View {
    var isBusy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(Theme.palette.slot)
            .frame(height: 18)
            .overlay(alignment: .trailing) {
                Circle()
                    .fill(isBusy ? Theme.highlighterLight : .white.opacity(0.7))
                    .frame(width: 6, height: 6)
                    .phaseAnimator(isBusy && !reduceMotion ? [1, 0.2] : [1]) { light, opacity in
                        light.opacity(opacity)
                    } animation: { _ in .easeInOut(duration: 0.35) }
                    .padding(.trailing, 10)
            }
            .accessibilityHidden(true)
    }
}

extension Theme {
    /// Lampu mesin struk selama membaca gambar, sama di kedua mode.
    static let highlighterLight = Color(red: 1, green: 0.84, blue: 0.35)
}

/// Tombol selebar layar untuk tindakan utama.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.palette.onButton)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.palette.button, in: Capsule())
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
            .background(Theme.palette.bottom.ignoresSafeArea())
    }
}

/// Latar layar. Warna atasnya rata dulu supaya menyatu dengan bar navigasi, baru bergradasi.
struct CounterBackground: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Theme.palette.top, location: 0.14),
            .init(color: Theme.palette.middle, location: 0.55),
            .init(color: Theme.palette.bottom, location: 0.88),
        ], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea()
    }
}

private struct CounterScreen: ViewModifier {
    @Environment(\.self) private var environment

    func body(content: Content) -> some View {
        // Skema bar dipaksa supaya teksnya kontras dengan `top`. Warnanya dikunci dulu, supaya tidak ikut berubah.
        let top = Color(Theme.palette.top.resolve(in: environment))
        let scheme: ColorScheme = Theme.palette.hasLightTop && environment.colorScheme == .light ? .light : .dark
        content
            .background(CounterBackground())
            .toolbarBackground(top, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(scheme, for: .navigationBar)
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
