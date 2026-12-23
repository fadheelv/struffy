import SwiftUI

/// Ikon kategori dan tombol. Satu warna tanpa bagian transparan, supaya jelas di ukuran kecil dan bisa diwarnai seperti teks.
enum StruffyIcon: CaseIterable {
    case food, groceries, goods, transport, bill, other
    case camera, screenshot, report
    /// Label harga, untuk langkah memilih kategori.
    case category

    init(category: String) {
        switch category {
        case "Makan & Minum": self = .food
        case "Belanja Harian": self = .groceries
        case "Belanja Barang": self = .goods
        case "Transportasi": self = .transport
        case "Tagihan": self = .bill
        default: self = .other
        }
    }
}

struct StruffyIconShape: Shape {
    let icon: StruffyIcon

    /// Semua ukuran digambar di kanvas 24 x 24, lalu diskalakan.
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        return drawing.applying(CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale, tx: rect.midX - 12 * scale, ty: rect.midY - 12 * scale))
    }

    private var drawing: Path {
        switch icon {
        case .food: bowl.union(steam)
        case .groceries: bag.union(shopping)
        case .goods: tote
        case .transport: car
        case .bill: bill
        case .other: other
        case .camera: camera
        case .screenshot: screenshot
        case .report: report
        case .category: tag
        }
    }

    // MARK: Makan & Minum

    private var bowl: Path {
        let bowl = Path {
            $0.move(to: CGPoint(x: 2.4, y: 11.6))
            $0.addLine(to: CGPoint(x: 21.6, y: 11.6))
            $0.addCurve(to: CGPoint(x: 15.4, y: 19.6), control1: CGPoint(x: 21.4, y: 15.4), control2: CGPoint(x: 19, y: 18.4))
            $0.addLine(to: CGPoint(x: 8.6, y: 19.6))
            $0.addCurve(to: CGPoint(x: 2.4, y: 11.6), control1: CGPoint(x: 5, y: 18.4), control2: CGPoint(x: 2.6, y: 15.4))
            $0.closeSubpath()
        }
        return Self.soft(bowl).union(Self.box(7.6, 18.4, 8.8, 3.4, 1.1))
    }

    private var steam: Path {
        let lines = Path { path in
            for (x, top) in [(7.4, 4.0), (12.0, 2.2), (16.6, 4.0)] {
                let middle = (top + 8.6) / 2
                path.move(to: CGPoint(x: x, y: 8.6))
                path.addQuadCurve(to: CGPoint(x: x, y: middle), control: CGPoint(x: x - 1.7, y: (middle + 8.6) / 2))
                path.addQuadCurve(to: CGPoint(x: x, y: top), control: CGPoint(x: x + 1.7, y: (middle + top) / 2))
            }
        }
        return Self.line(lines, 1.9)
    }

    // MARK: Belanja Harian

    /// Kantong kertas dengan tepi sobek dan kode batang seperti di perut maskot.
    private var bagOutline: Path {
        Path {
            $0.addLines([CGPoint(x: 3.8, y: 9.8)] + (0..<4).flatMap { index -> [CGPoint] in
                let x = 3.8 + CGFloat(index) * 4.1
                return [CGPoint(x: x + 2.05, y: 11.7), CGPoint(x: x + 4.1, y: 9.8)]
            } + [CGPoint(x: 19.2, y: 21.6), CGPoint(x: 4.8, y: 21.6)])
            $0.closeSubpath()
        }
    }

    private var bag: Path {
        Self.soft(bagOutline)
            .subtracting(Self.box(7.6, 14.6, 1.8, 4.2, 0.4))
            .subtracting(Self.box(10.7, 14.6, 2.8, 4.2, 0.4))
            .subtracting(Self.box(14.8, 14.6, 1.5, 4.2, 0.4))
    }

    /// Roti dan apel di dalam kantong.
    private var shopping: Path {
        let bread = Self.box(6.2, 1.2, 5, 16, 2.5)
            .applying(CGAffineTransform(translationX: 8.7, y: 9).rotated(by: -.pi / 14).translatedBy(x: -8.7, y: -9))
        let leaf = Path {
            $0.move(to: CGPoint(x: 15.6, y: 4.4))
            $0.addQuadCurve(to: CGPoint(x: 18.8, y: 1.4), control: CGPoint(x: 15.8, y: 1.4))
            $0.addQuadCurve(to: CGPoint(x: 15.6, y: 4.4), control: CGPoint(x: 18.6, y: 4.2))
        }
        return bread.union(Self.circle(15.4, 8.2, 3.3)).union(leaf).subtracting(Self.soft(bagOutline, 3.4))
    }

    // MARK: Belanja Barang

    /// Tas belanja toko. Talinya menyambung ke badan tas supaya tidak terbaca sebagai gembok.
    private var tote: Path {
        let body = Path {
            $0.addLines([CGPoint(x: 4.8, y: 8), CGPoint(x: 19.2, y: 8), CGPoint(x: 20.6, y: 21), CGPoint(x: 3.4, y: 21)])
            $0.closeSubpath()
        }
        func strap(from y: CGFloat) -> Path {
            Path {
                $0.move(to: CGPoint(x: 8.2, y: y))
                $0.addLine(to: CGPoint(x: 8.2, y: 6.2))
                $0.addArc(center: CGPoint(x: 12, y: 6.2), radius: 3.8, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                $0.addLine(to: CGPoint(x: 15.8, y: y))
            }
        }
        let front = Self.soft(body, 2)
        return front.subtracting(Self.line(strap(from: 11.6), 1.8)).union(Self.line(strap(from: 7), 1.8).subtracting(front))
    }

    // MARK: Transportasi

    private var windows: Path { Self.box(7.6, 6.8, 3.7, 3.7, 0.9).union(Self.box(12.8, 6.8, 3.4, 3.7, 0.9)) }

    private var car: Path {
        let cabin = Path {
            $0.move(to: CGPoint(x: 4.4, y: 12))
            $0.addLine(to: CGPoint(x: 6.4, y: 6.4))
            $0.addQuadCurve(to: CGPoint(x: 8.4, y: 5), control: CGPoint(x: 6.9, y: 5))
            $0.addLine(to: CGPoint(x: 14.6, y: 5))
            $0.addQuadCurve(to: CGPoint(x: 16.8, y: 6.2), control: CGPoint(x: 16, y: 5))
            $0.addLine(to: CGPoint(x: 19.8, y: 12))
            $0.closeSubpath()
        }
        var car = Self.soft(cabin).union(Self.box(1.2, 10.4, 21.6, 7.8, 3)).subtracting(windows)
        for x in [6.8, 17.2] {
            car = car.subtracting(Self.circle(x, 18, 3.9)).union(Self.circle(x, 18, 2.8).subtracting(Self.circle(x, 18, 0.9)))
        }
        return car
    }

    // MARK: Tagihan

    /// Lembar tagihan bertuliskan Rp. Bukan petir, karena tagihan tidak hanya listrik.
    private var bill: Path {
        let letters = Path {
            // R
            $0.move(to: CGPoint(x: 7.4, y: 12.2))
            $0.addLine(to: CGPoint(x: 7.4, y: 5.8))
            $0.addLine(to: CGPoint(x: 9, y: 5.8))
            $0.addArc(center: CGPoint(x: 9, y: 7.6), radius: 1.8, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            $0.addLine(to: CGPoint(x: 7.4, y: 9.4))
            $0.move(to: CGPoint(x: 9.2, y: 9.4))
            $0.addLine(to: CGPoint(x: 10.9, y: 12.2))
            // p
            $0.move(to: CGPoint(x: 13.4, y: 8.4))
            $0.addLine(to: CGPoint(x: 13.4, y: 14.2))
            $0.addEllipse(in: CGRect(x: 13.4, y: 8.4, width: 3.6, height: 3.8))
        }
        return Self.soft(Self.paper(CGRect(x: 3.8, y: 2.2, width: 16.4, height: 19.6), radius: 2.4))
            .subtracting(letters.strokedPath(StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)))
            .subtracting(billLines)
    }

    private var billLines: Path { Self.box(6.6, 15.6, 5, 1.8, 0.8) }

    // MARK: Lainnya

    /// Struk dengan tiga titik, tanda umum untuk "lainnya".
    private var other: Path {
        [7.8, 12.0, 16.2].reduce(Self.soft(Self.paper(CGRect(x: 3.8, y: 2.2, width: 16.4, height: 19.6), radius: 2.4))) {
            $0.subtracting(Self.circle($1, 10.6, 1.5))
        }
    }

    // MARK: Memilih kategori

    private static let tilt = CGAffineTransform(translationX: 12, y: 12)
        .rotated(by: .pi / 5).scaledBy(x: 0.94, y: 0.94).translatedBy(x: -12, y: -12)

    private var tag: Path {
        let label = Path {
            $0.addLines([
                CGPoint(x: 9.6, y: 1.8), CGPoint(x: 14.4, y: 1.8), CGPoint(x: 18.6, y: 6.6),
                CGPoint(x: 18.6, y: 21.4), CGPoint(x: 5.4, y: 21.4), CGPoint(x: 5.4, y: 6.6),
            ])
            $0.closeSubpath()
        }
        return Self.soft(label, 2.6).subtracting(Self.circle(12, 6.2, 1.9)).applying(Self.tilt).subtracting(tagLines)
    }

    private var tagLines: Path {
        Self.box(8.4, 11.6, 7.2, 2, 0.8).union(Self.box(8.4, 15.6, 4.6, 2, 0.8)).applying(Self.tilt)
    }

    // MARK: Tombol

    private var camera: Path {
        Self.box(1.8, 6.2, 20.4, 14.6, 4.2)
            .union(Self.box(7.4, 3.2, 9.2, 6, 2.2))
            .subtracting(Self.circle(12, 13.4, 4.7))
            .union(Self.circle(12, 13.4, 2.7))
    }

    /// Bukti bayar di layar ponsel.
    private var screenshot: Path {
        Self.box(4.8, 1.4, 14.4, 21.2, 3.8)
            .subtracting(Self.paper(CGRect(x: 7.6, y: 4.6, width: 8.8, height: 12.6), radius: 1))
            .union(Self.box(9.4, 7, 5.2, 1.7, 0.6))
            .union(Self.box(9.4, 10.4, 3.4, 1.7, 0.6))
    }

    /// Grafik batang dari potongan struk.
    private var report: Path {
        [(2.6, 12.0), (9.6, 3.2), (16.6, 8.0)].reduce(Path()) { path, bar in
            path.union(Self.soft(Self.paper(CGRect(x: bar.0, y: bar.1, width: 4.8, height: 21.4 - bar.1), radius: 0.8, teeth: 1)))
        }
    }

    // MARK: Bahan

    /// Kertas dengan sudut atas membulat dan tepi bawah sobek.
    fileprivate static func paper(_ rect: CGRect, radius: CGFloat, teeth: Int = 3) -> Path {
        let step = rect.width / CGFloat(teeth), tooth = step * 0.5
        return Path {
            $0.move(to: CGPoint(x: rect.minX, y: rect.maxY - tooth))
            $0.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            $0.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: rect.origin)
            $0.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
            $0.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius), control: CGPoint(x: rect.maxX, y: rect.minY))
            $0.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - tooth))
            for index in 0..<teeth {
                let x = rect.maxX - CGFloat(index) * step
                $0.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
                $0.addLine(to: CGPoint(x: x - step, y: rect.maxY - tooth))
            }
            $0.closeSubpath()
        }
    }

    /// Menumpulkan sudut tajam.
    private static func soft(_ path: Path, _ width: CGFloat = 1.2) -> Path {
        path.union(path.strokedPath(StrokeStyle(lineWidth: width, lineJoin: .round)))
    }

    private static func line(_ path: Path, _ width: CGFloat) -> Path {
        path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
    }

    private static func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}

/// Ikon satu warna yang ukurannya mengikuti teks di sebelahnya, untuk tombol dan pilihan.
struct StruffyGlyph: View {
    let icon: StruffyIcon
    @ScaledMetric private var size: CGFloat

    init(_ icon: StruffyIcon, size: CGFloat = 20) {
        self.icon = icon
        _size = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        StruffyIconShape(icon: icon).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Ikon putih di atas potongan struk berwarna.
struct IconStub: View {
    let icon: StruffyIcon
    let color: Color
    @ScaledMetric private var size: CGFloat

    init(icon: StruffyIcon, color: Color, size: CGFloat = 40) {
        self.icon = icon
        self.color = color
        _size = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        StruffyIconShape(icon: icon)
            .foregroundStyle(.white)
            .frame(width: size * 0.66, height: size * 0.66)
            .offset(y: -size * 0.04)
            .frame(width: size, height: size * 1.08)
            .background(color, in: ReceiptStub())
            .accessibilityHidden(true)
    }
}

private struct ReceiptStub: Shape {
    func path(in rect: CGRect) -> Path { StruffyIconShape.paper(rect, radius: rect.width * 0.26, teeth: 4) }
}
