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

/// Dari gambar ke transaksi: OCR, baca aturan, lalu simpan hanya kalau yakin dan bukan duplikat.
@MainActor
final class CaptureCoordinator {
    private let context: ModelContext
    private let recognizer: TextRecognizing
    private let today: () -> Date

    init(context: ModelContext, recognizer: TextRecognizing, today: @escaping () -> Date = Date.init) {
        self.context = context
        self.recognizer = recognizer
        self.today = today
    }

    func process(_ image: CGImage, kind: InputKind) async throws -> CaptureResult {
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

    private func category(for merchant: String) throws -> String {
        let key = Categorizer.key(for: merchant)
        let remembered = try context.fetch(
            FetchDescriptor<MerchantCategory>(predicate: #Predicate { $0.merchantKey == key }))
        return Categorizer(memory: remembered.reduce(into: [:]) { $0[$1.merchantKey] = $1.category })
            .category(for: merchant)
    }

    private func isDuplicate(_ fields: ReceiptFields) throws -> Bool {
        guard let day = fields.date, let date = Calendar.jakarta.date(from: day) else { return false }
        let sameDay = try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date == date }))
        let existing = sameDay.map {
            ReceiptFields(merchant: $0.merchant, date: day, total: $0.total, adminFee: $0.adminFee, source: fields.source)
        }
        return DuplicateCheck.isDuplicate(fields, among: existing)
    }
}
