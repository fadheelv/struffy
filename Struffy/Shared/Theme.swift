import ReceiptKit
import SwiftUI
import UIKit

/// Warna Struffy: meja kasir hijau, kertas struk putih, dan salinan nota kuning untuk hasil yang masih ragu.
enum Theme {
    /// Latar semua layar.
    static let counter = color(0x0A6B4F, 0x06281D)
    /// Celah mesin struk dan elemen yang masuk ke dalam meja.
    static let slot = color(0x04392A, 0x000000)
    static let paper = color(0xFFFFFF, 0x1E2C26)
    /// Salinan kuning: belum tercatat, masih perlu dicek.
    static let draftPaper = color(0xFFF1A8, 0x3A3312)
    static let ink = color(0x14201B, 0xEDF4F0)
    static let fadedInk = color(0x56645D, 0xA3B5AC)
    static let rule = color(0xB9C4BE, 0x52645B)
    /// Tombol utama. Teksnya selalu `buttonInk`.
    static let button = color(0xFFD23F, 0xFFD23F)
    static let buttonInk = color(0x14201B, 0x14201B)
    /// Stabilo di isian yang ragu, dan tinta peringatannya.
    static let highlighter = color(0xFFA6C9, 0x7A2850)
    static let warning = color(0xA3123F, 0xFF9EC2)
    /// Teks tautan di atas kertas.
    static let accent = color(0x0A6B4F, 0x61CC9E)

    private static func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) })
    }

    static func icon(for category: String) -> String {
        switch category {
        case "Makan & Minum": "fork.knife"
        case "Belanja Harian": "basket.fill"
        case "Transportasi": "car.fill"
        case "Tagihan": "bolt.fill"
        default: "tag.fill"
        }
    }

    /// Satu warna tetap per kategori di semua layar. Sudah dicek bisa dibedakan pada buta warna, terang dan gelap.
    static func color(for category: String) -> Color {
        switch category {
        case "Makan & Minum": color(0xE8502F, 0xEF6A4A)
        case "Belanja Harian": color(0x2B6BE0, 0x5B8DF0)
        case "Transportasi": color(0xC78500, 0xC98F0A)
        case "Tagihan": color(0x9A3FC4, 0xB46AD8)
        default: color(0x6F7C76, 0x82908A)
        }
    }

    /// Nama aplikasi pembayaran, atau `nil` untuk struk kertas dan sumber yang tidak dikenali.
    static func sourceName(_ source: String) -> String? {
        switch PaymentSource(rawValue: source) {
        case .gopay: "GoPay"
        case .dana: "DANA"
        case .ovo: "OVO"
        case .shopeepay: "ShopeePay"
        case .bank: "Bank"
        case .paperReceipt, .unknownScreenshot, nil: nil
        }
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Angka tinggi dan rapat, seperti cetakan "double height" di struk kasir. Ikut ukuran teks pilihan pengguna.
private struct ReceiptTotalFont: ViewModifier {
    @ScaledMetric private var size: CGFloat

    init(size: CGFloat) { _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle) }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: .heavy).width(.compressed).monospacedDigit())
    }
}

extension View {
    func receiptTotal(size: CGFloat) -> some View { modifier(ReceiptTotalFont(size: size)) }
}

extension Date {
    private static func style(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = .jakarta
        formatter.timeZone = Calendar.jakarta.timeZone
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = template
        return formatter
    }
    private static let day = style("EEEE, d MMMM")
    private static let month = style("MMMM yyyy")

    /// "Hari ini", "Kemarin", atau "Selasa, 22 Desember". Tahunnya sudah tertulis di kepala struk bulannya.
    var dayTitle: String {
        let calendar = Calendar.jakarta
        if calendar.isDateInToday(self) { return "Hari ini" }
        if calendar.isDateInYesterday(self) { return "Kemarin" }
        return Self.day.string(from: self)
    }
    /// "Desember 2026"
    var monthTitle: String { Self.month.string(from: self) }
}
