import Foundation

enum Rupiah {
    /// "Rp54.500"
    static func format(_ value: Int) -> String {
        let number = value.magnitude.formatted(.number.grouping(.automatic).locale(Locale(identifier: "id_ID")))
        return (value < 0 ? "-Rp" : "Rp") + number
    }
}
