import ReceiptKit
import SwiftUI
import UIKit

enum Theme {
    /// Latar layar dari atas ke bawah.
    static let top = Color.theme(0x2A5FEB, 0x101B3A)
    static let middle = Color.theme(0x8DB4FF, 0x0D142A)
    static let bottom = Color.theme(0xEDF3FF, 0x0A0F1E)
    /// Badan mesin struk: sisi yang kena cahaya, badannya, dan bibir bawahnya.
    static let machineLight = Color.theme(0x4B80FF, 0x2A3F7C)
    static let machine = Color.theme(0x1D4FDD, 0x17244C)
    static let machineEdge = Color.theme(0x1238A8, 0x0B1229)
    static let slot = Color.theme(0x0B1F5C, 0x03050B)
    static let button = Color.theme(0x1F54E6, 0x3566EA)
    /// Tautan dan pilihan di atas kertas.
    static let accent = Color.theme(0x1F54E6, 0x8FB0FF)
    /// Sinar pemindai, sama di kedua mode.
    static let laser = Color.theme(0xFF2D46, 0xFF4D62)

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

    /// Satu warna tetap per kategori di semua layar.
    /// Biru dan ungu, juga hijau dan abu-abu, mirip bagi sebagian orang buta warna, jadi warna selalu ditemani ikon atau nama.
    static func color(for category: String) -> Color {
        switch category {
        case "Makan & Minum": .theme(0xF0642F, 0xEE7245)
        case "Belanja Harian": .theme(0x2F6BFF, 0x5C8DFF)
        case "Belanja Barang": .theme(0xB80A9B, 0xC723AC)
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
        content.font(.system(size: size, weight: .heavy).width(.compressed).monospacedDigit()).fontDesign(.default)
    }
}

extension UIFont {
    /// Pasangan `struffyText()` untuk bagian yang masih UIKit.
    static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
    }
}

extension View {
    func receiptTotal(size: CGFloat) -> some View { modifier(ReceiptTotalFont(size: size)) }
    /// Huruf untuk semua teks selain angka total, yang memakai `receiptTotal`.
    func struffyText() -> some View { fontDesign(.rounded) }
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
    private static let date = style("d MMMM")
    private static let full = style("EEEE, d MMMM yyyy")
    private static let month = style("MMMM yyyy")
    private static let monthOnly = style("MMMM")

    /// "Hari ini", "Kemarin", atau "Selasa, 22 Desember". Tahunnya sudah tertulis di kepala struk bulannya.
    var dayTitle: String {
        let calendar = Calendar.jakarta
        if calendar.isDateInToday(self) { return "Hari ini" }
        if calendar.isDateInYesterday(self) { return "Kemarin" }
        return Self.day.string(from: self)
    }
    /// "Selasa, 22 Desember 2026"
    var fullTitle: String { Self.full.string(from: self) }
    /// "22 Desember"
    var dateTitle: String { Self.date.string(from: self) }
    /// "Desember"
    var monthName: String { Self.monthOnly.string(from: self) }
    /// "Desember 2026"
    var monthTitle: String { Self.month.string(from: self) }
}
