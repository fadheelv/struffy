import Foundation

public enum ReceiptDateParser {
    private static let months: [String: Int] = {
        let names: [[String]] = [
            ["jan", "januari", "january"], ["feb", "februari", "february"],
            ["mar", "maret", "march"], ["apr", "april"], ["mei", "may"],
            ["jun", "juni", "june"], ["jul", "juli", "july"],
            ["agu", "agt", "aug", "agustus", "august"], ["sep", "sept", "september"],
            ["okt", "oct", "oktober", "october"], ["nov", "november"],
            ["des", "dec", "desember", "december"],
        ]
        var result: [String: Int] = [:]
        for (index, group) in names.enumerated() {
            for name in group { result[name] = index + 1 }
        }
        return result
    }()

    /// Hari, bulan (angka atau nama), tahun. Tahun dua digit tidak boleh diikuti ":" atau "."
    /// plus angka, supaya jam di "22 Des 14:03" tidak terbaca sebagai tahun 2014.
    private static let pattern = try! NSRegularExpression(
        pattern: #"(?<!\d)(?<!\d[/\-.])(\d{1,2})(?:[/\-.](\d{1,2})[/\-.]|[\s/\-.]+([a-z]{3,})[\s/\-.,]+)(\d{4}|\d{2}(?![:.]\d))(?!\d)"#,
        options: .caseInsensitive
    )

    /// Tanggal valid pertama dalam teks, atau `nil`.
    public static func parse(_ text: String) -> DateComponents? {
        let whole = NSRange(text.startIndex..., in: text)
        for match in pattern.matches(in: text, range: whole) {
            func group(_ index: Int) -> String? {
                Range(match.range(at: index), in: text).map { String(text[$0]) }
            }
            guard let day = group(1).flatMap({ Int($0) }),
                  let month = group(2).flatMap({ Int($0) }) ?? group(3).flatMap({ months[$0.lowercased()] }),
                  let year = group(4).flatMap({ Int($0) })
            else { continue }
            let date = DateComponents(year: year < 100 ? 2000 + year : year, month: month, day: day)
            if isValid(date) { return date }
        }
        return nil
    }

    public static func isFuture(_ c: DateComponents, today: Date, calendar: Calendar = .jakarta) -> Bool {
        guard let date = calendar.date(from: c) else { return false }
        return date > calendar.startOfDay(for: today)
    }

    /// `Calendar` menggeser 31/02 ke Maret, jadi hasilnya dicek balik.
    private static func isValid(_ c: DateComponents) -> Bool {
        guard let date = Calendar.jakarta.date(from: c) else { return false }
        return Calendar.jakarta.dateComponents([.year, .month, .day], from: date) == c
    }
}
