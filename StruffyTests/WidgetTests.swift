import SwiftData
import XCTest
@testable import Struffy

@MainActor
final class WidgetTests: XCTestCase {
    private func date(_ month: Int, _ day: Int) -> Date {
        Calendar.jakarta.date(from: DateComponents(year: month == 1 ? 2027 : 2026, month: month, day: day))!
    }

    private func transaction(_ merchant: String, _ total: Int, _ date: Date, admin: Int? = nil, order: Double = 0) -> Transaction {
        Transaction(merchant: merchant, date: date, total: total, adminFee: admin, category: "Tagihan", source: "dana",
                    createdAt: Date(timeIntervalSince1970: order))
    }

    func testTotalAndBarsMatchHome() {
        let all = [transaction("PLN", 200_000, date(12, 3), admin: 2_500), transaction("Kopi", 25_000, date(12, 20)),
                   transaction("Lama", 90_000, date(11, 30))]
        let content = WidgetContent(all, pending: 2, today: date(12, 23))
        let report = MonthReport(all, month: date(12, 1), today: date(12, 23))
        XCTAssertEqual(content.total, 227_500)
        XCTAssertEqual(content.total, report.total)
        XCTAssertEqual(content.bars.map(\.amount), report.bars.map(\.amount))
        XCTAssertEqual(content.count, 2)
        XCTAssertEqual(content.pending, 2)
        XCTAssertEqual(content.month, "Desember")
    }

    func testRecentShowsTwoNewestWithAdminFee() {
        let all = [transaction("A", 1_000, date(12, 1)), transaction("B", 2_000, date(12, 5), order: 1),
                   transaction("C", 3_000, date(12, 5), admin: 500, order: 2)]
        let recent = WidgetContent(all, pending: 0, today: date(12, 23)).recent
        XCTAssertEqual(recent.map(\.merchant), ["C", "B"])
        XCTAssertEqual(recent.map(\.amount), [3_500, 2_000])
    }

    // Widget dijadwalkan semalam sebelumnya, jadi totalnya harus kembali nol tanpa aplikasi dibuka.
    func testNewMonthStartsEmpty() {
        let content = WidgetContent([transaction("A", 1_000, date(12, 31))], pending: 0, today: date(1, 1))
        XCTAssertEqual(content.total, 0)
        XCTAssertEqual(content.count, 0)
        XCTAssertTrue(content.recent.isEmpty)
        XCTAssertEqual(content.month, "Januari")
    }

    func testReadsStoreWrittenByAppAndTreatsMissingStoreAsEmpty() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("widget-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Struffy.store")
        let drafts = PendingStore(folder: folder.appendingPathComponent("pending"))
        XCTAssertEqual(try WidgetContent.load(store: url, drafts: drafts, days: [date(12, 23)]).first?.total, 0)

        let container = try ModelContainer(for: Transaction.self, MerchantCategory.self, configurations: ModelConfiguration(url: url))
        container.mainContext.insert(transaction("A", 7_500, date(12, 23)))
        container.mainContext.insert(transaction("Lama", 9_000, date(10, 23)))
        try container.mainContext.save()
        let contents = try WidgetContent.load(store: url, drafts: drafts, days: [date(12, 23), date(1, 1)])
        XCTAssertEqual(contents.map(\.total), [7_500, 0])
    }

    func testCountingDraftsKeepsUnreadableFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("draf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("rusak.json")
        try Data("rusak".utf8).write(to: file)
        let content = try WidgetContent.load(store: folder.appendingPathComponent("tidak-ada.store"),
                                             drafts: PendingStore(folder: folder), days: [date(12, 23)])
        XCTAssertEqual(content.first?.pending, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
    }

    func testBrokenStoreIsAnErrorNotZero() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rusak-\(UUID().uuidString).store")
        try Data(repeating: 7, count: 8_192).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try WidgetContent.load(store: url, drafts: .shared, days: [date(12, 23)]))
    }
}
