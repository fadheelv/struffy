import Foundation

extension String {
    /// Kecocokan regex pertama, tidak peka huruf besar.
    func firstMatch(_ pattern: String) -> Range<String.Index>? {
        range(of: pattern, options: [.regularExpression, .caseInsensitive])
    }

    func matches(_ pattern: String) -> Bool { firstMatch(pattern) != nil }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
