import CoreGraphics
import Foundation
import Observation
import OSLog
import ReceiptKit

/// Keadaan layar selama gambar dibaca dan hasilnya diputuskan.
@MainActor @Observable
final class CaptureModel {
    struct Pending: Identifiable {
        let id = UUID()
        let fields: ReceiptFields
        let reasons: [ReviewReason]
        let photoFilename: String
        let category: String
        let ocrLines: [String]
        /// Ada kalau hasil ini datang dari Share Extension.
        var draftID: UUID?
        /// Draf dari Share Extension yang mirip transaksi yang sudah ada. Ditandai supaya pengguna tahu alasannya.
        var isDuplicate = false
    }

    enum ReviewOutcome { case saved, duplicate }

    private(set) var isReading = false
    private(set) var review: Pending?
    private(set) var duplicate: Pending?
    var message: String?
    var toast: Transaction?

    @ObservationIgnored private let coordinator: CaptureCoordinator
    @ObservationIgnored private let drafts: PendingStore

    init(coordinator: CaptureCoordinator, drafts: PendingStore = .shared) {
        self.coordinator = coordinator
        self.drafts = drafts
    }

    /// Membuka draf pertama dari Share Extension di layar Cek hasil, kalau layar sedang kosong.
    func openSharedDraft() {
        guard review == nil, duplicate == nil, !isReading, let draft = drafts.first() else { return }
        review = Pending(fields: draft.fields, reasons: draft.reasons, photoFilename: draft.photoFilename,
                         category: draft.category, ocrLines: draft.ocrLines, draftID: draft.id,
                         isDuplicate: draft.isDuplicate)
    }

    func capture(_ image: CGImage, kind: InputKind) async {
        guard !isReading else { return }
        isReading = true
        defer { isReading = false }
        do {
            switch try await coordinator.process(image, kind: kind) {
            case .saved(let transaction):
                toast = transaction
            case .review(let fields, let reasons, let photo, let category, let lines):
                review = Pending(fields: fields, reasons: reasons, photoFilename: photo, category: category, ocrLines: lines)
            case .duplicate(let fields, let photo, let category, let lines):
                duplicate = Pending(fields: fields, reasons: [], photoFilename: photo, category: category, ocrLines: lines)
            case .rejected(.incomingMoney):
                message = CaptureMessage.incomingMoney
            }
        } catch CaptureError.noText {
            message = CaptureMessage.noText
        } catch {
            fail(CaptureMessage.failed, error)
        }
    }

    /// Melempar `CaptureError` kalau isian belum lengkap. Duplikat baru disimpan setelah pengguna setuju.
    func finishReview(_ draft: ReceiptDraft, allowDuplicate: Bool = false) throws -> ReviewOutcome {
        guard let pending = review else { return .saved }
        let fields = draft.fields(source: pending.fields.source)
        if !allowDuplicate, fields.total != nil, try coordinator.isDuplicate(fields) { return .duplicate }
        let transaction = try coordinator.save(
            fields, category: draft.category, photoFilename: pending.photoFilename, ocrLines: pending.ocrLines)
        review = nil
        if let id = pending.draftID { drafts.remove(id) }
        toast = transaction
        if draft.category != pending.category { try coordinator.remember(draft.category, for: fields.merchant) }
        return .saved
    }

    func cancelReview() {
        if let review {
            PhotoStore.delete(review.photoFilename)
            if let id = review.draftID { drafts.remove(id) }
        }
        review = nil
    }

    func saveDuplicate() {
        guard let pending = duplicate else { return }
        duplicate = nil
        do {
            toast = try coordinator.save(
                pending.fields, category: pending.category, photoFilename: pending.photoFilename, ocrLines: pending.ocrLines)
        } catch {
            PhotoStore.delete(pending.photoFilename)
            fail("Transaksi tidak bisa disimpan. Coba lagi.", error)
        }
    }

    func discardDuplicate() {
        if let duplicate { PhotoStore.delete(duplicate.photoFilename) }
        duplicate = nil
    }

    func update(_ transaction: Transaction, with draft: ReceiptDraft) throws {
        let fields = draft.fields(source: PaymentSource(rawValue: transaction.source) ?? .paperReceipt)
        let categoryChanged = draft.category != transaction.category
        try coordinator.update(transaction, with: fields, category: draft.category)
        if categoryChanged { try coordinator.remember(draft.category, for: fields.merchant) }
    }

    func delete(_ transaction: Transaction) throws {
        if toast?.id == transaction.id { toast = nil }
        try coordinator.delete(transaction)
    }

    #if DEBUG
    /// Hanya untuk `DemoData`.
    func showDemo(_ pending: Pending) { review = pending }
    func showDemo(_ transaction: Transaction) { toast = transaction }
    #endif

    private func fail(_ text: String, _ error: Error) {
        Logger(subsystem: "com.fadhil.struffy", category: "capture").error("\(error)")
        message = text
    }
}
