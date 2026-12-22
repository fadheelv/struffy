import Foundation

/// Vision sering membaca kolom label dan kolom angka sebagai blok terpisah.
/// Blok yang sebaris digabung dulu supaya "TOTAL" tidak berpasangan dengan angka baris lain.
public enum LineAssembler {
    public static func lines(from boxes: [TextBox]) -> [String] {
        var rows: [[TextBox]] = []
        for box in straightened(boxes).sorted(by: { $0.minY + $0.maxY < $1.minY + $1.maxY }) {
            let best = rows.indices
                .map { index in (index: index, overlap: rows[index].map { overlap($0, box) }.max() ?? 0) }
                .max { $0.overlap < $1.overlap }
            if let best, best.overlap >= 0.5 {
                rows[best.index].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows.map { row in
            latinized(row.sorted { $0.minX < $1.minX }.map(\.text).joined(separator: " "))
        }
    }

    /// Vision kadang memilih huruf Kiril (U+04xx) atau Yunani (U+03xx) yang bentuknya sama dengan huruf Latin.
    /// Tanpa ini "Kopi" dan "TOTAL" terlihat benar di layar tapi tidak cocok dengan kata kunci.
    private static let lookalikes: [Character: Character] = [
        "\u{0410}": "A", "\u{0412}": "B", "\u{0415}": "E", "\u{041A}": "K", "\u{041C}": "M", "\u{041D}":
        "H", "\u{041E}": "O", "\u{0420}": "P", "\u{0421}": "C", "\u{0422}": "T", "\u{0423}": "Y",
        "\u{0425}": "X", "\u{0406}": "I", "\u{0405}": "S", "\u{0408}": "J", "\u{0430}": "a", "\u{0435}":
        "e", "\u{043A}": "k", "\u{043C}": "m", "\u{043E}": "o", "\u{0440}": "p", "\u{0441}": "c",
        "\u{0442}": "t", "\u{0443}": "y", "\u{0445}": "x", "\u{0456}": "i", "\u{0455}": "s", "\u{0458}":
        "j",
        "\u{0391}": "A", "\u{0392}": "B", "\u{0395}": "E", "\u{0396}": "Z", "\u{0397}": "H", "\u{0399}":
        "I", "\u{039A}": "K", "\u{039C}": "M", "\u{039D}": "N", "\u{039F}": "O", "\u{03A1}": "P",
        "\u{03A4}": "T", "\u{03A5}": "Y", "\u{03A7}": "X", "\u{03BF}": "o",
    ]

    private static func latinized(_ text: String) -> String {
        String(text.map { lookalikes[$0] ?? $0 })
    }

    /// Kertas yang miring atau melengkung membuat ujung kanan baris naik atau turun. Tiap kotak digeser
    /// mengikuti kemiringan rata-rata teks di ketinggian yang sama. Teks panjang lebih berbobot
    /// karena kemiringannya terukur lebih teliti.
    private static func straightened(_ boxes: [TextBox]) -> [TextBox] {
        boxes.map { box in
            var weights = 0.0, slopes = 0.0
            for other in boxes {
                let distance = ((other.minY + other.maxY) - (box.minY + box.maxY)) / 2 / 0.05
                let weight = (other.maxX - other.minX) * exp(-distance * distance)
                weights += weight
                slopes += weight * other.slope
            }
            guard weights > 0 else { return box }
            let shift = slopes / weights * ((box.minX + box.maxX) / 2 - 0.5)
            var result = box
            result.minY -= shift
            result.maxY -= shift
            return result
        }
    }

    /// Tumpang-tindih vertikal sebagai bagian dari tinggi kotak yang lebih pendek.
    private static func overlap(_ a: TextBox, _ b: TextBox) -> Double {
        let shorter = min(a.maxY - a.minY, b.maxY - b.minY)
        guard shorter > 0 else { return 0 }
        return (min(a.maxY, b.maxY) - max(a.minY, b.minY)) / shorter
    }
}
