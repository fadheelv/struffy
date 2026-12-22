import ReceiptKit
import SwiftUI
import UIKit

enum Theme {
    /// Hijau tinta. Lebih terang di mode gelap supaya teksnya tetap terbaca.
    static let accent = Color(uiColor: UIColor {
        $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.38, green: 0.80, blue: 0.62, alpha: 1)
            : UIColor(red: 0.04, green: 0.42, blue: 0.31, alpha: 1)
    })
    /// Latar tombol utama dengan teks putih, sama di kedua mode.
    static let button = Color(red: 0.04, green: 0.42, blue: 0.31)

    static func icon(for category: String) -> String {
        switch category {
        case "Makan & Minum": "fork.knife"
        case "Belanja Harian": "basket"
        case "Transportasi": "car"
        case "Tagihan": "doc.text"
        default: "tag"
        }
    }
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
    private static let day = style("EEEE, d MMMM yyyy")
    private static let month = style("MMMM yyyy")

    /// "Selasa, 22 Desember 2026"
    var dayTitle: String { Self.day.string(from: self) }
    /// "Desember 2026"
    var monthTitle: String { Self.month.string(from: self) }
}
