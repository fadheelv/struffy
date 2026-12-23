import Foundation

public struct Categorizer {
    /// Belanja Harian untuk yang habis dipakai, Belanja Barang untuk yang dipakai lama.
    public static let all = ["Makan & Minum", "Belanja Harian", "Belanja Barang", "Transportasi", "Tagihan", "Lainnya"]

    /// Dicek berurutan, per kata utuh, supaya "tol" tidak cocok dengan "Tolong".
    private static let keywords: [(category: String, words: String)] = [
        ("Belanja Harian", "indomaret|alfamart|alfamidi|superindo|hypermart|lotte mart"),
        ("Makan & Minum", "kopi|cafe|coffee|resto|warung|bakso|mcd|kfc|starbucks|kenangan|janji jiwa"),
        ("Transportasi", "spbu|pertamina|shell|grab|gojek|krl|mrt|parkir|tol"),
        ("Tagihan", "pln|pdam|indihome|telkomsel|bpjs"),
        // Marketplace sengaja tidak ada, karena isinya bisa apa saja, termasuk pulsa dan makanan.
        ("Belanja Barang", #"uniqlo|h&m|zara|matahari|miniso|mr\.? ?d\.?i\.?y|ace hardware|azko|ikea|informa|gramedia|erafone|ibox|electronic city|decathlon|sociolla"#),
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
