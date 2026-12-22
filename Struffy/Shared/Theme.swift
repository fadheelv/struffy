import ReceiptKit
import SwiftUI
import UIKit

/// Warna latar dan tombol. Kertas, tinta, dan kategori tetap sama di semua pilihan.
struct Palette {
    /// Bagian atas layar, tempat judul dan celah mesin.
    let top: Color
    /// Teks dan ikon di atas `top`.
    let onTop: Color
    /// Tengah gradasi, lalu bagian bawah layar tempat tombol.
    let middle: Color
    let bottom: Color
    let slot: Color
    let button: Color
    let onButton: Color
    /// Tautan dan pilihan di atas kertas.
    let accent: Color
    /// `true` kalau `top` cukup terang untuk teks gelap di mode terang.
    var hasLightTop = false

    /// Biru cerah ke putih kebiruan.
    static let biru = Palette(
        top: .theme(0x2A5FEB, 0x101B3A), onTop: .theme(0xFFFFFF, 0xFFFFFF),
        middle: .theme(0x8DB4FF, 0x0D142A), bottom: .theme(0xEDF3FF, 0x0A0F1E),
        slot: .theme(0x173C9E, 0x04070F), button: .theme(0x1F54E6, 0x3566EA), onButton: .theme(0xFFFFFF, 0xFFFFFF),
        accent: .theme(0x1F54E6, 0x8FB0FF))
    /// Ungu ke merah muda lalu putih hangat, tombol hitam.
    static let senja = Palette(
        top: .theme(0x6B3FF0, 0x1E1240), onTop: .theme(0xFFFFFF, 0xFFFFFF),
        middle: .theme(0xFF9CC6, 0x2A1230), bottom: .theme(0xFFF4EE, 0x120C1A),
        slot: .theme(0x35189A, 0x07030F), button: .theme(0x15131C, 0xF4F1FA), onButton: .theme(0xFFFFFF, 0x15131C),
        accent: .theme(0x6B3FF0, 0xBDA5FF))
    /// Koral dengan biru tua.
    static let koral = Palette(
        top: .theme(0xFF6F5E, 0x3A1A1C), onTop: .theme(0x14233C, 0xFFFFFF),
        middle: .theme(0xFFC4B8, 0x1F1520), bottom: .theme(0xFFF3F0, 0x10131C),
        slot: .theme(0x14233C, 0x05070C), button: .theme(0x14233C, 0xFF8273), onButton: .theme(0xFFFFFF, 0x14233C),
        accent: .theme(0xC23A2B, 0xFF9B8E), hasLightTop: true)
}

enum Theme {
    static let palette: Palette = {
        #if DEBUG
        // `-warna senja` atau `-warna koral` untuk membandingkan pilihan di layar yang sama.
        switch UserDefaults.standard.string(forKey: "warna") {
        case "senja": return .senja
        case "koral": return .koral
        default: break
        }
        #endif
        return .biru
    }()

    static let paper = Color.theme(0xFFFFFF, 0x1B2338)
    /// Belum tercatat, masih perlu dicek.
    static let draftPaper = Color.theme(0xFFF9E8, 0x2B2719)
    static let ink = Color.theme(0x121828, 0xF1F4FB)
    static let fadedInk = Color.theme(0x5A6478, 0xA5B0C6)
    static let rule = Color.theme(0xCBD2E0, 0x46516B)
    /// Stabilo di isian yang ragu, dan tinta peringatannya.
    static let highlighter = Color.theme(0xFFE27A, 0x6B5510)
    static let warning = Color.theme(0x8A4600, 0xFFCF6B)
    static let danger = Color.theme(0xC22536, 0xFF8E98)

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
        case "Makan & Minum": .theme(0xF0642F, 0xEE7245)
        case "Belanja Harian": .theme(0x2F6BFF, 0x5C8DFF)
        case "Transportasi": .theme(0x0E9384, 0x1FA595)
        case "Tagihan": .theme(0x8B5CF6, 0xA07BFA)
        default: .theme(0x7B8599, 0x8A95AB)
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

extension Color {
    fileprivate static func theme(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) })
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
