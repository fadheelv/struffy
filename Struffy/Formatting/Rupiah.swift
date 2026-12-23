import Foundation

enum Rupiah {
    /// "Rp54.500"
    static func format(_ value: Int) -> String {
        let number = value.magnitude.formatted(.number.grouping(.automatic).locale(Locale(identifier: "id_ID")))
        return (value < 0 ? "-Rp" : "Rp") + number
    }

    /// Teks isian nominal. Kosong kalau belum diisi.
    static func typed(_ value: Int?) -> String { value.map(format) ?? "" }

    static func amount(from text: String) -> Int? { Int(digits(text)) }

    /// Satu suntingan di isian nominal: teks barunya dengan titik ribuan, dan posisi kursornya.
    /// `nil` kalau lebih dari 12 digit, supaya tidak melewati batas Int saat dijumlahkan.
    static func edit(_ text: String, range: NSRange, with typed: String) -> (text: String, caret: Int)? {
        let old = text as NSString
        var range = range
        // Yang dihapus titik ribuan: hapus digit di sebelah kirinya, karena titiknya akan muncul lagi.
        if typed.isEmpty, range.length == 1, old.substring(with: range) == ".", range.location > 0 {
            range = NSRange(location: range.location - 1, length: 2)
        }
        let edited = digits(old.replacingCharacters(in: range, with: typed))
        guard edited.count <= 12 else { return nil }
        let result = self.typed(Int(edited))
        // Kursor dijaga dari kanan: jumlah digit sesudahnya tidak berubah, walau titiknya bergeser.
        var remaining = digits(old.substring(from: range.location + range.length)).count
        var caret = result.count
        for character in result.reversed() where remaining > 0 {
            caret -= 1
            if character.isNumber { remaining -= 1 }
        }
        // Kursor di kiri titik, menempel ke digit yang baru diketik.
        if caret > 0, (result as NSString).substring(with: NSRange(location: caret - 1, length: 1)) == "." { caret -= 1 }
        return (result, caret)
    }

    private static func digits(_ text: String) -> String { text.filter { $0.isASCII && $0.isNumber } }
}
