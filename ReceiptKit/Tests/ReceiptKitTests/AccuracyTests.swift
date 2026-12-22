import XCTest
@testable import ReceiptKit

final class AccuracyTests: XCTestCase {
    private struct Expected: Decodable {
        let kind: String
        let merchant: String?
        let date: String?
        let total: Int?
    }

    private struct Baseline: Decodable {
        let total: Double
        let date: Double
        let merchant: Double
        let maxConfidentWrong: Int
        /// Bagian dari `maxConfidentWrong` yang total atau tanggalnya salah. Harus selalu 0.
        let maxConfidentWrongTotalOrDate: Int
    }

    func testFixtureAccuracy() throws {
        let folder = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let baseline = try JSONDecoder().decode(
            Baseline.self, from: Data(contentsOf: folder.appendingPathComponent("baseline.json")))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let texts = Set(files.filter { $0.pathExtension == "txt" }.map { $0.deletingPathExtension().lastPathComponent })
        let jsons = Set(files.filter { $0.pathExtension == "json" }.map { $0.deletingPathExtension().lastPathComponent })
            .subtracting(["baseline"])
        XCTAssertEqual(texts, jsons, "Setiap fixture harus punya .txt dan .json")
        let names = texts.intersection(jsons).sorted()
        XCTAssertFalse(names.isEmpty)

        let today = try XCTUnwrap(Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 31)))
        var correct = ["total": 0, "date": 0, "merchant": 0]
        var confidentWrong: [String] = []
        var confidentWrongTotalOrDate: [String] = []

        for name in names {
            let expected = try JSONDecoder().decode(
                Expected.self, from: Data(contentsOf: folder.appendingPathComponent(name + ".json")))
            let text = try String(contentsOf: folder.appendingPathComponent(name + ".txt"), encoding: .utf8)
            let kind: InputKind
            switch expected.kind {
            case "camera": kind = .camera
            case "screenshot": kind = .screenshot
            default: XCTFail("\(name): kind tidak dikenal: \(expected.kind)"); continue
            }

            let lines = text.split(whereSeparator: \.isNewline).map(String.init)
            let fields: ReceiptFields?
            var isConfident = false
            switch ReceiptParser.parse(lines: lines, kind: kind, today: today) {
            case .confident(let f): fields = f; isConfident = true
            case .needsReview(let f, _): fields = f
            case .rejected: fields = nil
            }

            let date = fields?.date.map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
            let results = [
                "total": fields?.total == expected.total,
                "date": date == expected.date,
                // "Tanpa nama" sama dengan null di JSON.
                "merchant": Categorizer.key(for: fields?.merchant ?? "Tanpa nama")
                    == Categorizer.key(for: expected.merchant ?? "Tanpa nama"),
            ]
            for (field, isCorrect) in results where isCorrect { correct[field]! += 1 }
            let wrong = results.filter { !$0.value }.keys.sorted()
            if !wrong.isEmpty { print("salah | \(name) | \(wrong.joined(separator: ", "))") }
            if isConfident && !wrong.isEmpty { confidentWrong.append(name) }
            if isConfident && wrong.contains(where: { $0 != "merchant" }) { confidentWrongTotalOrDate.append(name) }
        }

        print("field | benar/jumlah | %")
        for (field, minimum) in [("total", baseline.total), ("date", baseline.date), ("merchant", baseline.merchant)] {
            let accuracy = Double(correct[field]!) / Double(names.count)
            print("\(field) | \(correct[field]!)/\(names.count) | \(String(format: "%.1f", accuracy * 100))")
            XCTAssertGreaterThanOrEqual(accuracy, minimum, field)
        }
        // Angka terpenting: hasil yakin langsung tersimpan tanpa dicek pengguna.
        print("yakin tapi salah | \(confidentWrong.count) | \(confidentWrong.joined(separator: ", "))")
        XCTAssertLessThanOrEqual(confidentWrong.count, baseline.maxConfidentWrong, "\(confidentWrong)")
        print("yakin tapi total/tanggal salah | \(confidentWrongTotalOrDate.count) | \(confidentWrongTotalOrDate.joined(separator: ", "))")
        XCTAssertLessThanOrEqual(
            confidentWrongTotalOrDate.count, baseline.maxConfidentWrongTotalOrDate, "\(confidentWrongTotalOrDate)")
    }
}
