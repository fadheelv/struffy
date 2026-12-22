import Foundation

public struct Categorizer {
    public static let all = ["Makan & Minum", "Belanja Harian", "Transportasi", "Tagihan", "Lainnya"]

    /// Dicek berurutan, per kata utuh, supaya "tol" tidak cocok dengan "Tolong".
    private static let keywords: [(category: String, words: String)] = [
        ("Belanja Harian", "indomaret|alfamart|alfamidi|superindo|hypermart|lotte mart"),
        ("Makan & Minum", "kopi|cafe|coffee|resto|warung|bakso|mcd|kfc|starbucks|kenangan|janji jiwa"),
        ("Transportasi", "spbu|pertamina|shell|grab|gojek|krl|mrt|parkir|tol"),
        ("Tagihan", "pln|pdam|indihome|telkomsel|bpjs"),
    ]

    private let memory: [String: String]

    /// - Parameter memory: koreksi pengguna, dari `key(for:)` ke kategori. Menang atas kata kunci.
    public init(memory: [String: String]) {
        self.memory = memory
    }

    public func category(for merchant: String) -> String {
        let key = Self.key(for: merchant)
        return memory[key]
            ?? Self.keywords.first { key.matches(#"\b(\#($0.words))\b"#) }?.category
            ?? "Lainnya"
    }

    public static func key(for merchant: String) -> String {
        merchant.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
