import Foundation
import OSLog
import ReceiptKit

/// Hasil baca yang belum dicek pengguna, dari Share Extension maupun dari aplikasi.
struct PendingDraft: Codable, Equatable, Identifiable {
    var id = UUID()
    var fields: ReceiptFields
    var reasons: [ReviewReason]
    var photoFilename: String
    var category: String
    var ocrLines: [String]
    var isDuplicate: Bool
    var createdAt = Date()
}

/// Draf disimpan sebagai file JSON di App Group, bukan sebagai `Transaction`.
/// Dengan begitu transaksi yang belum dicek tidak pernah tercatat, walau aplikasinya belum dibuka.
struct PendingStore {
    let folder: URL

    static let shared = PendingStore(folder: SharedStore.directory.appendingPathComponent("pending", isDirectory: true))

    func save(_ draft: PendingDraft) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(draft).write(to: url(for: draft.id), options: .atomic)
    }

    /// Draf paling lama lebih dulu. File yang tidak bisa dibaca dihapus supaya tidak macet di situ.
    func all() -> [PendingDraft] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var drafts: [PendingDraft] = []
        for file in files where file.pathExtension == "json" {
            do {
                drafts.append(try JSONDecoder().decode(PendingDraft.self, from: Data(contentsOf: file)))
            } catch {
                Logger(subsystem: "com.fadhil.struffy", category: "share").error("Draf rusak dihapus: \(error)")
                try? FileManager.default.removeItem(at: file)
            }
        }
        return drafts.sorted { $0.createdAt < $1.createdAt }
    }

    /// Jumlah draf untuk widget. Hanya menghitung file, karena membersihkan draf rusak adalah tugas aplikasi.
    var count: Int {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.count { $0.pathExtension == "json" }
    }

    func first() -> PendingDraft? { all().first }

    func remove(_ id: UUID) { try? FileManager.default.removeItem(at: url(for: id)) }

    private func url(for id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".json") }
}
