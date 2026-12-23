import Foundation
import ReceiptKit

/// Titik koma, karena di Excel berbahasa Indonesia koma adalah tanda desimal. BOM membuat Excel membacanya sebagai UTF-8.
enum CSVExport {
    static func write(_ transactions: [Transaction]) throws -> URL {
        let file = try ExportFolder.file(named: "Struffy \(ExportFolder.today).csv")
        try Data(text(transactions).utf8).write(to: file, options: .atomic)
        return file
    }

    static func text(_ transactions: [Transaction]) -> String {
        let header = ["Tanggal", "Toko", "Kategori", "Harga", "Biaya admin", "Total", "Dibayar lewat"]
        let rows = transactions.sorted { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }.map {
            [ExportFolder.day($0.date), cell($0.merchant), cell($0.category), String($0.total), String($0.adminFee ?? 0),
             String($0.spent), source($0.source)]
        }
        return "\u{FEFF}" + ([header] + rows).map { $0.joined(separator: ";") + "\r\n" }.joined()
    }

    private static func source(_ source: String) -> String {
        Theme.sourceName(source) ?? (source == PaymentSource.paperReceipt.rawValue ? "Struk kertas" : "Screenshot")
    }

    private static func cell(_ text: String) -> String {
        // Tanda petik di depan membuat Excel membacanya sebagai teks, bukan rumus.
        let safe = text.first.map { "=+-@\t\r".contains($0) } == true ? "'" + text : text
        guard safe.contains(where: { ";\"\n\r".contains($0) }) else { return safe }
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
