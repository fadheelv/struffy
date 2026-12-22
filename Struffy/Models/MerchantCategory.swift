import SwiftData

/// Koreksi kategori dari pengguna, diingat per toko.
@Model
final class MerchantCategory {
    /// `Categorizer.key(for:)`.
    @Attribute(.unique) var merchantKey: String
    var category: String

    init(merchantKey: String, category: String) {
        self.merchantKey = merchantKey
        self.category = category
    }
}
