import SwiftUI

/// Maskot Struffy: selembar struk kecil yang hidup. Ekspresinya menggantikan lampu status,
/// jadi keadaan aplikasi terbaca tanpa perlu dijelaskan.
struct Mascot: View {
    enum Mood { case ready, reading, happy }

    var mood: Mood = .ready
    /// Arah lirikan, dari -1 (kiri) sampai 1 (kanan). `nil` berarti menatap ke depan.
    var gaze: CGFloat?
    var height: CGFloat = 54

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBlinking = false

    /// Semua ukuran digambar di kanvas 100 x 120, lalu diskalakan.
    private var unit: CGFloat { height / 120 }

    var body: some View {
        ZStack {
            MascotPaper()
                .fill(LinearGradient(colors: [.white, Self.shade], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.25), radius: 5 * unit, y: 5 * unit)
            stripes.offset(y: 27 * unit)
            cheeks
            face
        }
        .frame(width: 100 * unit, height: height)
        .rotationEffect(.degrees(mood == .happy ? 5 : -5), anchor: .bottom)
        .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.6), value: mood)
        .keyframeAnimator(initialValue: 0.0, trigger: mood == .happy && !reduceMotion) { view, lift in
            view.offset(y: lift * unit)
        } keyframes: { _ in
            // Melompat dua kali saat struk tersimpan.
            KeyframeTrack {
                let jump = mood == .happy && !reduceMotion ? -20.0 : 0
                CubicKeyframe(jump, duration: 0.14)
                CubicKeyframe(0, duration: 0.14)
                CubicKeyframe(jump * 0.5, duration: 0.11)
                SpringKeyframe(0, duration: 0.25)
            }
        }
        .task(id: reduceMotion) {
            while !reduceMotion, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(.random(in: 2.5...5)))
                isBlinking = true
                try? await Task.sleep(for: .milliseconds(120))
                isBlinking = false
            }
        }
        .accessibilityHidden(true)
    }

    private var face: some View {
        VStack(spacing: 5 * unit) {
            HStack(spacing: 22 * unit) { eye; eye }
                .phaseAnimator(mood == .reading && !reduceMotion ? [-1.0, 1.0] : [0]) { eyes, side in
                    eyes.offset(x: side * 9 * unit)
                } animation: { _ in .easeInOut(duration: 0.4) }
                .offset(x: (gaze ?? 0) * 4 * unit)
            Smile()
                .stroke(Self.ink, style: StrokeStyle(lineWidth: 5 * unit, lineCap: .round))
                .frame(width: (mood == .happy ? 24 : 16) * unit, height: (mood == .happy ? 10 : 6) * unit)
        }
        // Wajahnya ikut menoleh dan menunduk ke arah kode batang di bawahnya.
        .offset(x: (gaze ?? 0) * 6 * unit, y: (gaze == nil ? -17 : -14) * unit)
        .animation(.snappy(duration: 0.2), value: gaze)
    }

    @ViewBuilder private var eye: some View {
        if mood == .happy {
            Smile()
                .stroke(Self.ink, style: StrokeStyle(lineWidth: 6 * unit, lineCap: .round))
                .frame(width: 15 * unit, height: 9 * unit)
                .rotationEffect(.degrees(180))
                .frame(height: 21 * unit)
        } else {
            Capsule()
                .fill(Self.ink)
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white).frame(width: 5.5 * unit).padding(3 * unit)
                }
                .frame(width: 15 * unit, height: 21 * unit)
                .scaleEffect(y: isBlinking ? 0.12 : 1)
                .animation(.easeOut(duration: 0.07), value: isBlinking)
        }
    }

    private var cheeks: some View {
        HStack(spacing: 48 * unit) {
            ForEach(0..<2, id: \.self) { _ in
                Ellipse().fill(Self.blush).frame(width: 15 * unit, height: 9 * unit)
            }
        }
        .offset(y: -7 * unit)
    }

    /// Kode batang di perutnya, dengan warna kategori yang sama seperti di struk.
    private var stripes: some View {
        HStack(spacing: 3 * unit) {
            ForEach(Array(Self.stripes.enumerated()), id: \.offset) { _, stripe in
                Rectangle().fill(stripe.color).frame(width: stripe.width * unit)
            }
        }
        .frame(height: 24 * unit)
    }

    // Maskotnya selalu kertas putih, juga di mode gelap, supaya tetap satu karakter yang sama.
    private static let ink = Color(red: 0.07, green: 0.09, blue: 0.16)
    private static let shade = Color(red: 0.88, green: 0.92, blue: 1)
    private static let blush = Color(red: 1, green: 0.62, blue: 0.58)
    private static let stripes: [(color: Color, width: CGFloat)] = [
        (Color(red: 0.94, green: 0.39, blue: 0.18), 12), (Color(red: 0.18, green: 0.42, blue: 1), 6),
        (Color(red: 0.05, green: 0.58, blue: 0.52), 17), (Color(red: 0.55, green: 0.36, blue: 0.96), 10),
        (Color(red: 0.94, green: 0.39, blue: 0.18), 5),
    ]
}

/// Struk dengan sudut atas membulat dan tepi bawah sobek.
private struct MascotPaper: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.height / 120, inset = 8 * unit, radius = 20 * unit, tooth = 11 * unit
        let left = rect.minX + inset, right = rect.maxX - inset, teeth = 4
        let step = (right - left) / CGFloat(teeth)
        var path = Path()
        path.move(to: CGPoint(x: left, y: rect.maxY - tooth))
        path.addLine(to: CGPoint(x: left, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: left + radius, y: rect.minY), control: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: right - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: right, y: rect.minY + radius), control: CGPoint(x: right, y: rect.minY))
        path.addLine(to: CGPoint(x: right, y: rect.maxY - tooth))
        for index in 0..<teeth {
            let x = right - CGFloat(index) * step
            path.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
            path.addLine(to: CGPoint(x: x - step, y: rect.maxY - tooth))
        }
        path.closeSubpath()
        return path
    }
}

private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: rect.minX, y: rect.minY))
            $0.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY * 2))
        }
    }
}

/// Tulisan nama aplikasi. Hurufnya bulat dan sedikit goyang, supaya sekarakter dengan maskotnya.
struct Wordmark: View {
    static let headerSize: CGFloat = 32
    var size = headerSize
    private let letters: [(String, angle: Double, rise: CGFloat)] = [
        ("S", -5, 0), ("t", 3, -0.03), ("r", -2, 0.01), ("u", 4, -0.02), ("f", -3, 0.01), ("f", 3, -0.03), ("y", -4, 0),
    ]

    var body: some View {
        HStack(spacing: -size * 0.02) {
            ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                Text(letter.0)
                    .font(.system(size: size, weight: .black, design: .rounded))
                    .rotationEffect(.degrees(letter.angle))
                    .offset(y: letter.rise * size)
            }
        }
        .foregroundStyle(.white)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Struffy")
    }
}
