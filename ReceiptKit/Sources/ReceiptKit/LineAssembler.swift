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
            row.sorted { $0.minX < $1.minX }.map(\.text).joined(separator: " ")
        }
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
