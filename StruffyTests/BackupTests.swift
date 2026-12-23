import ReceiptKit
import SwiftData
import XCTest
@testable import Struffy

@MainActor
final class BackupTests: XCTestCase {
    private var root: URL!
    private var oldPhone: URL!
    private var newPhone: URL!

    override func setUpWithError() throws {
        root = .temporaryDirectory.appendingPathComponent("uji-\(UUID().uuidString)")
        oldPhone = root.appendingPathComponent("lama")
        newPhone = root.appendingPathComponent("baru")
        try FileManager.default.createDirectory(at: oldPhone, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private func date(_ day: Int) -> Date {
        Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: day))!
    }

    private func photos(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    private func fill(_ context: ModelContext) throws {
        try Data([0xFF, 0xD8, 0xFF, 1]).write(to: oldPhone.appendingPathComponent("a.jpg"))
        context.insert(Transaction(
            merchant: "Kopi Contoh", date: date(22), total: 25_000, adminFee: 1_000, category: "Makan & Minum",
            source: "gopay", photoFilename: "a.jpg", ocrLines: ["KOPI", "TOTAL 25.000"]))
        context.insert(Transaction(
            merchant: "Toko Contoh", date: date(21), total: 54_500, category: "Belanja Harian", source: "paperReceipt",
            photoFilename: "sudah-hilang.jpg"))
        context.insert(MerchantCategory(merchantKey: "kopi contoh", category: "Makan & Minum"))
        try context.save()
    }

    func testRestoresEverythingOnANewPhone() async throws {
        let old = try SharedStore.container(inMemory: true), new = try SharedStore.container(inMemory: true)
        try fill(old.mainContext)
        let file = try await Backup.create(from: old.mainContext, photos: oldPhone)
        let result = try await Backup.restore(file, into: new.mainContext, photos: newPhone)
        XCTAssertEqual(result, Backup.Result(added: 2, existing: 0))

        let all = try new.mainContext.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.total)]))
        let before = try old.mainContext.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.total)]))
        XCTAssertEqual(all.map(\.id), before.map(\.id))
        XCTAssertEqual(all.map(\.merchant), ["Kopi Contoh", "Toko Contoh"])
        XCTAssertEqual(all.map(\.date), [date(22), date(21)])
        XCTAssertEqual(all.map(\.spent), [26_000, 54_500])
        XCTAssertEqual(all[0].ocrLines, ["KOPI", "TOTAL 25.000"])
        XCTAssertEqual(all[0].photoFilename, "a.jpg")
        XCTAssertEqual(try Data(contentsOf: newPhone.appendingPathComponent("a.jpg")), Data([0xFF, 0xD8, 0xFF, 1]))
        // Foto yang memang sudah hilang tidak boleh menggagalkan sisanya.
        XCTAssertNil(all[1].photoFilename)
        XCTAssertEqual(try new.mainContext.fetch(FetchDescriptor<MerchantCategory>()).map(\.merchantKey), ["kopi contoh"])
        withExtendedLifetime((old, new)) {}
    }

    func testRestoringKeepsWhatIsAlreadyThere() async throws {
        let container = try SharedStore.container(inMemory: true)
        let context = container.mainContext
        try fill(context)
        let file = try await Backup.create(from: context, photos: oldPhone)
        let coffee = try XCTUnwrap(context.fetch(FetchDescriptor<Transaction>()).first { $0.total == 25_000 })
        coffee.merchant = "Nama Baru"
        try XCTUnwrap(context.fetch(FetchDescriptor<MerchantCategory>()).first).category = "Lainnya"
        try context.save()

        let result = try await Backup.restore(file, into: context, photos: oldPhone)
        XCTAssertEqual(result, Backup.Result(added: 0, existing: 2))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Transaction>()), 2)
        XCTAssertEqual(coffee.merchant, "Nama Baru")
        XCTAssertEqual(try context.fetch(FetchDescriptor<MerchantCategory>()).map(\.category), ["Lainnya"])
        withExtendedLifetime(container) {}
    }

    func testRejectsFilesItCannotTrust() async throws {
        let container = try SharedStore.container(inMemory: true)
        let file = root.appendingPathComponent("rusak.struffy")
        try Data("bukan cadangan".utf8).write(to: file)
        await assertFails(file, .damaged, container)

        // File yang terpotong, misalnya karena unduhannya berhenti di tengah.
        let old = try SharedStore.container(inMemory: true)
        try fill(old.mainContext)
        let whole = try Data(contentsOf: await Backup.create(from: old.mainContext, photos: oldPhone))
        try whole.prefix(whole.count * 2 / 3).write(to: file)
        await assertFails(file, .damaged, container)
        withExtendedLifetime(old) {}

        let entry = Backup.Entry(id: UUID(), merchant: "Toko", date: date(1), total: 5_000, adminFee: nil, category: "Lainnya",
                                 source: "paperReceipt", photo: nil, createdAt: date(1), ocrLines: [])
        var noTotal = entry
        noTotal.total = 0
        // Satu catatan tanpa total membuat seluruh file ditolak, bukan dipulihkan sebagian diam-diam.
        try await assertFails(archive(.init(version: 1, transactions: [entry, noTotal], categories: [:])), .damaged, container)
        try await assertFails(archive(.init(version: 2, transactions: [entry], categories: [:])), .tooNew, container)
        // Nama foto dari file tidak boleh menunjuk ke luar folder foto.
        try Data([1]).write(to: root.appendingPathComponent("rahasia.jpg"))
        var outside = entry
        outside.photo = "../rahasia.jpg"
        try await assertFails(archive(.init(version: 1, transactions: [outside], categories: [:])), .damaged, container)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<Transaction>()), 0)
        XCTAssertEqual(photos(in: newPhone), [])
    }

    private func archive(_ contents: Backup.Contents) async throws -> URL {
        try await Backup.write(contents, photos: oldPhone)
    }

    private func assertFails(_ file: URL, _ expected: Backup.Failure, _ container: ModelContainer, line: UInt = #line) async {
        do {
            _ = try await Backup.restore(file, into: container.mainContext, photos: newPhone)
            XCTFail("Seharusnya ditolak", line: line)
        } catch { XCTAssertEqual(error as? Backup.Failure, expected, line: line) }
    }

    func testCSV() {
        let rows = [
            Transaction(merchant: "Kopi; \"Enak\"", date: date(22), total: 25_000, adminFee: 1_000, category: "Makan & Minum", source: "gopay"),
            // Excel menjalankan sel yang diawali tanda ini sebagai rumus.
            Transaction(merchant: "=1+1", date: date(2), total: 54_500, category: "Lainnya", source: "paperReceipt"),
        ]
        XCTAssertEqual(CSVExport.text(rows), """
        \u{FEFF}Tanggal;Toko;Kategori;Harga;Biaya admin;Total;Dibayar lewat
        2026-12-02;'=1+1;Lainnya;54500;0;54500;Struk kertas
        2026-12-22;"Kopi; ""Enak""\";Makan & Minum;25000;1000;26000;GoPay

        """.replacingOccurrences(of: "\n", with: "\r\n"))
    }
}
