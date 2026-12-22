import Foundation

public enum DuplicateCheck {
    /// Duplikat kalau toko (tanpa beda huruf besar dan spasi), tanggal, dan total sama persis.
    public static func isDuplicate(_ f: ReceiptFields, among existing: [ReceiptFields]) -> Bool {
        existing.contains {
            Categorizer.key(for: $0.merchant) == Categorizer.key(for: f.merchant)
                && $0.date == f.date
                && $0.total == f.total
        }
    }
}
