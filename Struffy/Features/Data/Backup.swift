import AppleArchive
import Foundation
import ReceiptKit
import SwiftData
import System

/// Cadangan semua catatan dalam satu file `.struffy`: arsip terkompresi berisi daftar catatan, lalu fotonya satu per satu.
/// Draf yang belum dicek tidak ikut, karena belum menjadi catatan.
enum Backup {
    static let fileExtension = "struffy"
    private static let version = 1
    private static let listName = "catatan.json"
    /// Batas ukuran satu isi arsip, supaya file rusak tidak meminta memori berlebihan.
    private static let maxEntrySize: UInt64 = 200_000_000

    enum Failure: Error, Equatable { case damaged, tooNew }

    struct Result: Equatable { var added: Int, existing: Int }

    struct Entry: Codable {
        var id: UUID
        var merchant: String
        var date: Date
        var total: Int
        var adminFee: Int?
        var category: String
        var source: String
        var photo: String?
        var createdAt: Date
        var ocrLines: [String]

        /// Sama dengan batas isian nominal: 12 digit.
        var isValid: Bool {
            let amounts = 0..<1_000_000_000_000
            return total > 0 && amounts.contains(total) && amounts.contains(adminFee ?? 0) && photo.map(Backup.isPlainName) != false
        }
    }

    struct Contents: Codable {
        var version: Int
        var transactions: [Entry]
        /// Koreksi kategori per toko.
        var categories: [String: String]
    }

    private struct Version: Decodable { var version: Int }

    // MARK: Membuat

    @MainActor
    static func create(from context: ModelContext, photos: URL = PhotoStore.folder) async throws -> URL {
        let entries = try context.fetch(FetchDescriptor<Transaction>()).map { transaction in
            // Foto yang filenya sudah tidak ada dicatat sebagai tanpa foto.
            let photo = transaction.photoFilename.flatMap {
                FileManager.default.fileExists(atPath: photos.appendingPathComponent($0).path) ? $0 : nil
            }
            return Entry(
                id: transaction.id, merchant: transaction.merchant, date: transaction.date, total: transaction.total,
                adminFee: transaction.adminFee, category: transaction.category, source: transaction.source,
                photo: photo, createdAt: transaction.createdAt, ocrLines: transaction.ocrLines)
        }
        let categories = try context.fetch(FetchDescriptor<MerchantCategory>())
            .reduce(into: [String: String]()) { $0[$1.merchantKey] = $1.category }
        return try await write(Contents(version: version, transactions: entries, categories: categories), photos: photos)
    }

    /// `nonisolated` dan `async`, jadi kompresinya berjalan di luar main thread.
    nonisolated static func write(_ contents: Contents, photos: URL) async throws -> URL {
        let file = try ExportFolder.file(named: "Cadangan Struffy \(ExportFolder.today).\(fileExtension)")
        guard let path = FilePath(file),
              let output = ArchiveByteStream.fileStream(
                path: path, mode: .writeOnly, options: [.create, .truncate], permissions: FilePermissions(rawValue: 0o600)),
              let compressor = ArchiveByteStream.compressionStream(using: .lzfse, writingTo: output),
              let encoder = ArchiveStream.encodeStream(writingTo: compressor)
        else { throw CocoaError(.fileWriteUnknown) }

        do {
            try append(JSONEncoder().encode(contents), named: listName, to: encoder)
            for name in Set(contents.transactions.compactMap(\.photo)).sorted() {
                try append(Data(contentsOf: photos.appendingPathComponent(name)), named: name, to: encoder)
            }
            // Menutup stream menulis sisa datanya, jadi kegagalannya juga berarti cadangannya tidak utuh.
            try encoder.close()
            try compressor.close()
            try output.close()
        } catch {
            try? encoder.close()
            try? compressor.close()
            try? output.close()
            try? FileManager.default.removeItem(at: file)
            throw error
        }
        return file
    }

    private static func append(_ data: Data, named name: String, to encoder: ArchiveStream) throws {
        let header = ArchiveHeader()
        header.append(.uint(key: .init("TYP"), value: UInt64(ArchiveHeader.EntryType.regularFile.rawValue)))
        header.append(.string(key: .init("PAT"), value: name))
        header.append(.blob(key: .init("DAT"), size: UInt64(data.count)))
        try encoder.writeHeader(header)
        try data.withUnsafeBytes { try encoder.writeBlob(key: .init("DAT"), from: $0) }
    }

    // MARK: Memulihkan

    /// Hanya menambah catatan yang belum ada. File dibaca dan diperiksa utuh dulu, baru ada yang disimpan.
    @MainActor
    static func restore(_ file: URL, into context: ModelContext, photos: URL = PhotoStore.folder) async throws -> Result {
        let staging = URL.temporaryDirectory.appendingPathComponent("pulih-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        let contents = try await unpack(file, into: staging)

        var known = Set(try context.fetch(FetchDescriptor<Transaction>()).map(\.id))
        let keys = Set(try context.fetch(FetchDescriptor<MerchantCategory>()).map(\.merchantKey))
        var copied: [URL] = []
        var added = 0
        do {
            try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
            for entry in contents.transactions where known.insert(entry.id).inserted {
                var photo = entry.photo
                if let name = entry.photo {
                    var target = photos.appendingPathComponent(name)
                    if FileManager.default.fileExists(atPath: target.path) {
                        target = photos.appendingPathComponent(UUID().uuidString + ".jpg")
                    }
                    try FileManager.default.copyItem(at: staging.appendingPathComponent(name), to: target)
                    copied.append(target)
                    photo = target.lastPathComponent
                }
                let transaction = Transaction(
                    merchant: entry.merchant, date: entry.date, total: entry.total, adminFee: entry.adminFee,
                    category: entry.category, source: entry.source, photoFilename: photo, ocrLines: entry.ocrLines,
                    createdAt: entry.createdAt)
                transaction.id = entry.id
                context.insert(transaction)
                added += 1
            }
            for (key, category) in contents.categories where !keys.contains(key) {
                context.insert(MerchantCategory(merchantKey: key, category: category))
            }
            try context.save()
        } catch {
            context.rollback()
            copied.forEach { try? FileManager.default.removeItem(at: $0) }
            throw error
        }
        return Result(added: added, existing: contents.transactions.count - added)
    }

    /// Isi arsip dibaca satu per satu, bukan diekstrak langsung, supaya file buatan orang lain
    /// tidak bisa menulis ke luar folder sementara.
    nonisolated private static func unpack(_ file: URL, into folder: URL) async throws -> Contents {
        guard let path = FilePath(file),
              let input = ArchiveByteStream.fileStream(path: path, mode: .readOnly, options: [], permissions: [])
        else { throw CocoaError(.fileReadUnknown) }
        defer { try? input.close() }
        guard let decompressor = ArchiveByteStream.decompressionStream(readingFrom: input) else { throw Failure.damaged }
        defer { try? decompressor.close() }
        guard let decoder = ArchiveStream.decodeStream(readingFrom: decompressor) else { throw Failure.damaged }
        defer { try? decoder.close() }

        guard let list = try next(in: decoder), list.name == listName,
              let version = try? JSONDecoder().decode(Version.self, from: list.data).version
        else { throw Failure.damaged }
        guard version <= Self.version else { throw Failure.tooNew }
        guard let contents = try? JSONDecoder().decode(Contents.self, from: list.data),
              contents.transactions.allSatisfy(\.isValid)
        else { throw Failure.damaged }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var missing = Set(contents.transactions.compactMap(\.photo))
        while let photo = try next(in: decoder) {
            guard missing.remove(photo.name) != nil else { throw Failure.damaged }
            try photo.data.write(to: folder.appendingPathComponent(photo.name))
        }
        guard missing.isEmpty else { throw Failure.damaged }
        return contents
    }

    private static func next(in decoder: ArchiveStream) throws -> (name: String, data: Data)? {
        do {
            guard let header = try decoder.readHeader() else { return nil }
            guard case .string(_, let name)? = header.field(forKey: .init("PAT")),
                  case .blob(_, let size, _)? = header.field(forKey: .init("DAT")), size <= maxEntrySize
            else { throw Failure.damaged }
            var data = Data(count: Int(size))
            try data.withUnsafeMutableBytes { try decoder.readBlob(key: .init("DAT"), into: $0) }
            return (name, data)
        } catch { throw Failure.damaged }
    }

    private static func isPlainName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/") && name != listName
    }
}

/// Tempat sementara file yang akan dibagikan. Dikosongkan setiap kali membuat file baru.
enum ExportFolder {
    private static let folder = URL.temporaryDirectory.appendingPathComponent("ekspor", isDirectory: true)

    static func file(named name: String) throws -> URL {
        clear()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(name)
    }

    static func clear() { try? FileManager.default.removeItem(at: folder) }

    static var today: String { day(.now) }

    /// "2026-12-23"
    static func day(_ date: Date) -> String {
        let parts = Calendar.jakarta.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}
