import CoreGraphics
import Foundation
import ReceiptKit
import ReceiptOCR
import SwiftData

enum CaptureResult {
    case saved(Transaction)
    case review(ReceiptFields, [ReviewReason], photoFilename: String, category: String, ocrLines: [String])
    case duplicate(ReceiptFields, photoFilename: String, category: String, ocrLines: [String])
    case rejected(RejectReason)
}

enum CaptureError: Error, Equatable {
    case noText, totalMissing, dateMissing
}

/// Dari gambar ke transaksi: OCR, baca aturan, lalu dicek pengguna.
/// Hanya Share Extension yang menyimpan sendiri, itu pun kalau hasilnya yakin dan bukan duplikat.
@MainActor
final class CaptureCoordinator {
    private let context: ModelContext
    private let recognizer: TextRecognizing
    let today: () -> Date

    init(context: ModelContext, recognizer: TextRecognizing, today: @escaping () -> Date = Date.init) {
        self.context = context
        self.recognizer = recognizer
        self.today = today
    }

    /// Dengan `autoSave: false`, hasil yang yakin pun dikembalikan sebagai `.review` tanpa alasan ragu.
    func process(_ image: CGImage, kind: InputKind, autoSave: Bool = true) async throws -> CaptureResult {
        let lines = try await recognizer.lines(in: image)
        guard !lines.isEmpty else { throw CaptureError.noText }

        let fields: ReceiptFields
        let reasons: [ReviewReason]
        switch ReceiptParser.parse(lines: lines, kind: kind, today: today()) {
        case .rejected(let reason): return .rejected(reason)
        case .confident(let parsed): (fields, reasons) = (parsed, [])
        case .needsReview(let parsed, let why): (fields, reasons) = (parsed, why)
        }

        let photo = try PhotoStore.save(image)
        do {
            let category = try category(for: fields.merchant)
            if !reasons.isEmpty {
                return .review(fields, reasons, photoFilename: photo, category: category, ocrLines: lines)
            }
            if try isDuplicate(fields) {
                return .duplicate(fields, photoFilename: photo, category: category, ocrLines: lines)
            }
            guard autoSave else {
                return .review(fields, [], photoFilename: photo, category: category, ocrLines: lines)
            }
            return .saved(try save(fields, category: category, photoFilename: photo, ocrLines: lines))
        } catch {
            PhotoStore.delete(photo)
            throw error
        }
    }

    /// Juga dipanggil dari layar Cek hasil. Transaksi tanpa total atau tanggal tidak pernah disimpan.
    @discardableResult
    func save(
        _ fields: ReceiptFields, category: String, photoFilename: String?, ocrLines: [String]
    ) throws -> Transaction {
        guard let total = fields.total, total > 0 else { throw CaptureError.totalMissing }
        guard let date = fields.date.flatMap(Calendar.jakarta.date(from:)) else { throw CaptureError.dateMissing }

        let transaction = Transaction(
            merchant: fields.merchant, date: date, total: total, adminFee: fields.adminFee,
            category: category, source: fields.source.rawValue, photoFilename: photoFilename, ocrLines: ocrLines)
        context.insert(transaction)
        do {
            try context.save()
        } catch {
            context.delete(transaction)
            throw error
        }
        return transaction
    }

    /// Mengubah transaksi dengan aturan simpan yang sama seperti `save`.
    func update(_ transaction: Transaction, with fields: ReceiptFields, category: String) throws {
        guard let total = fields.total, total > 0 else { throw CaptureError.totalMissing }
        guard let date = fields.date.flatMap(Calendar.jakarta.date(from:)) else { throw CaptureError.dateMissing }
        transaction.merchant = fields.merchant
        transaction.date = date
        transaction.total = total
        transaction.adminFee = fields.adminFee
        transaction.category = category
        try context.save()
    }

    func delete(_ transaction: Transaction) throws {
        let photo = transaction.photoFilename
        context.delete(transaction)
        try context.save()
        if let photo { PhotoStore.delete(photo) }
    }

    /// Mengingat koreksi kategori untuk toko yang sama.
    func remember(_ category: String, for merchant: String) throws {
        // Semua struk tanpa nama akan ikut berubah kalau ini diingat.
        guard merchant != ReceiptDraft.unnamedMerchant else { return }
        let key = Categorizer.key(for: merchant)
        let existing = try context.fetch(
            FetchDescriptor<MerchantCategory>(predicate: #Predicate { $0.merchantKey == key })).first
        if let existing {
            existing.category = category
        } else {
            context.insert(MerchantCategory(merchantKey: key, category: category))
        }
        try context.save()
    }

    private func category(for merchant: String) throws -> String {
        let key = Categorizer.key(for: merchant)
        let remembered = try context.fetch(
            FetchDescriptor<MerchantCategory>(predicate: #Predicate { $0.merchantKey == key }))
        return Categorizer(memory: remembered.reduce(into: [:]) { $0[$1.merchantKey] = $1.category })
            .category(for: merchant)
    }

    func isDuplicate(_ fields: ReceiptFields) throws -> Bool {
        guard let day = fields.date, let date = Calendar.jakarta.date(from: day) else { return false }
        let sameDay = try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date == date }))
        let existing = sameDay.map {
            ReceiptFields(merchant: $0.merchant, date: day, total: $0.total, adminFee: $0.adminFee, source: fields.source)
        }
        return DuplicateCheck.isDuplicate(fields, among: existing)
    }
}
