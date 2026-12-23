import Foundation

/// Struk kasir biasanya mencetak nama toko dengan huruf besar semua. Di daftar, nama seperti itu terasa berteriak
/// dan sulit dibedakan, jadi ditulis ulang dengan huruf besar di awal kata.
enum MerchantName {
    /// Singkatan yang mengandung huruf vokal. Yang tanpa vokal, seperti PT atau KFC, dikenali tanpa daftar.
    private static let abbreviations: Set<String> = [
        "ATM", "BCA", "BNI", "BRI", "IKEA", "KAI", "RSUD", "SPBU", "UD", "XXI",
    ]
    private static let shortWords: Set<String> = ["JL", "DR", "NY"]

    /// Nama yang sudah punya huruf kecil dibiarkan, karena ejaannya memang disengaja.
    static func tidy(_ name: String) -> String {
        guard !name.contains(where: \.isLowercase) else { return name }
        var result = ""
        var word = ""
        for character in name {
            if character.isLetter {
                word.append(character)
            } else {
                result += tidyWord(word, after: result.last)
                word = ""
                result.append(character)
            }
        }
        return result + tidyWord(word, after: result.last)
    }

    private static func tidyWord(_ word: String, after previous: Character?) -> String {
        // "MCDONALD'S" jadi "Mcdonald's", bukan "Mcdonald'S".
        if word.count == 1, previous == "'" || previous == "’" { return word.lowercased() }
        let isAbbreviation = abbreviations.contains(word)
            || !shortWords.contains(word) && !word.contains(where: "AIUEO".contains)
        return isAbbreviation ? word : word.prefix(1) + word.dropFirst().lowercased()
    }
}
