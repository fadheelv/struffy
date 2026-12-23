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

    /// Satu halaman hasil pindai. Gambarnya baru dibuka saat gilirannya, supaya banyak halaman tidak memenuhi memori.
    typealias Page = @MainActor () -> CGImage?

    struct Batch: Equatable {
        let saved: Int
        let count: Int
        let spent: Int
    }

    private enum Question { case review(Pending), duplicate(Pending), message(String) }

    enum ReviewOutcome { case saved, duplicate }

    private(set) var isReading = false
    private(set) var review: Pending?
    private(set) var duplicate: Pending?
    var message: String? { didSet { if message == nil { finishIfDone() } } }
    /// Ada kalau `toast` merangkum beberapa foto sekaligus.
    private(set) var batch: Batch?

    /// Halaman yang belum dibaca, dan posisi halaman yang sedang dibaca. `pageCount` nol berarti tidak ada pemindaian.
    private var pages: [Page] = []
    private(set) var pageNumber = 0
    private(set) var pageCount = 0
    /// Hasil yang perlu dijawab pengguna, ditunda sampai semua halaman terbaca.
    private var questions: [Question] = []
    @ObservationIgnored private var saved: [Transaction] = []
    var toast: Transaction?

    @ObservationIgnored private let coordinator: CaptureCoordinator
    @ObservationIgnored private let drafts: PendingStore

    init(coordinator: CaptureCoordinator, drafts: PendingStore = .shared) {
        self.coordinator = coordinator
        self.drafts = drafts
    }

    /// Membuka draf pertama dari Share Extension di layar Cek hasil, kalau layar sedang kosong.
    func openSharedDraft() {
        guard review == nil, duplicate == nil, !isBusy, let draft = drafts.first() else { return }
        review = Pending(fields: draft.fields, reasons: draft.reasons, photoFilename: draft.photoFilename,
                         category: draft.category, ocrLines: draft.ocrLines, draftID: draft.id,
                         isDuplicate: draft.isDuplicate)
    }

    var isBusy: Bool { isReading || pageCount > 0 }
    /// Masih ada halaman atau pertanyaan, dan tidak ada yang sedang ditampilkan.
    var canContinue: Bool { !(pages.isEmpty && questions.isEmpty) && !isReading && !isAsking }
    var waitingCount: Int { questions.count }
    private var isAsking: Bool { review != nil || duplicate != nil || message != nil }

    func scan(_ new: [Page]) {
        pages += new
        pageCount += new.count
    }

    /// Membaca semua halaman, tiap halaman satu struk, lalu menampilkan satu pertanyaan yang tertunda.
    /// Dipanggil lagi setelah pertanyaan itu dijawab.
    func readPages() async {
        guard canContinue else { return }
        var failures: [String] = []
        while !pages.isEmpty {
            let page = pages.removeFirst()
            pageNumber += 1
            var result = Question.message(CaptureMessage.failed)
            if let image = page() {
                guard let question = await read(image, kind: .camera) else { continue }
                result = question
            }
            if case .message(let text) = result {
                failures.append(pageCount > 1 ? "Foto \(pageNumber): \(text)" : text)
            } else {
                questions.append(result)
            }
        }
        if !failures.isEmpty { questions.insert(.message(failures.joined(separator: "\n")), at: 0) }
        if !questions.isEmpty { ask(questions.removeFirst()) }
        finishIfDone()
    }

    func capture(_ image: CGImage, kind: InputKind) async {
        guard !isBusy else { return }
        if let question = await read(image, kind: kind) { ask(question) }
    }

    /// `nil` kalau langsung tersimpan.
    private func read(_ image: CGImage, kind: InputKind) async -> Question? {
        isReading = true
        defer { isReading = false }
        do {
            switch try await coordinator.process(image, kind: kind) {
            case .saved(let transaction):
                didSave(transaction)
                return nil
            case .review(let fields, let reasons, let photo, let category, let lines):
                return .review(Pending(fields: fields, reasons: reasons, photoFilename: photo, category: category, ocrLines: lines))
            case .duplicate(let fields, let photo, let category, let lines):
                return .duplicate(Pending(fields: fields, reasons: [], photoFilename: photo, category: category, ocrLines: lines))
            case .rejected(.incomingMoney):
                return .message(CaptureMessage.incomingMoney)
            }
        } catch CaptureError.noText {
            return .message(CaptureMessage.noText)
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "capture").error("\(error)")
            return .message(CaptureMessage.failed)
        }
    }

    private func ask(_ question: Question) {
        switch question {
        case .review(let pending): review = pending
        case .duplicate(let pending): duplicate = pending
        case .message(let text): message = text
        }
    }

    private func didSave(_ transaction: Transaction) {
        if pageCount > 1 {
            saved.append(transaction)
        } else {
            batch = nil
            toast = transaction
        }
    }

    /// Menutup pemindaian dan merangkumnya, setelah semua halaman terbaca dan semua pertanyaan terjawab.
    private func finishIfDone() {
        guard pageCount > 0, pages.isEmpty, questions.isEmpty, !isReading, !isAsking else { return }
        if let last = saved.last {
            batch = Batch(saved: saved.count, count: pageCount, spent: saved.reduce(0) { $0 + $1.spent })
            toast = last
        }
        saved = []
        (pageNumber, pageCount) = (0, 0)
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
        didSave(transaction)
        finishIfDone()
        if draft.category != pending.category { try coordinator.remember(draft.category, for: fields.merchant) }
        return .saved
    }

    func cancelReview() {
        if let review {
            PhotoStore.delete(review.photoFilename)
            if let id = review.draftID { drafts.remove(id) }
        }
        review = nil
        finishIfDone()
    }

    func saveDuplicate() {
        guard let pending = duplicate else { return }
        duplicate = nil
        defer { finishIfDone() }
        do {
            didSave(try coordinator.save(
                pending.fields, category: pending.category, photoFilename: pending.photoFilename, ocrLines: pending.ocrLines))
        } catch {
            PhotoStore.delete(pending.photoFilename)
            fail("Transaksi tidak bisa disimpan. Coba lagi.", error)
        }
    }

    func discardDuplicate() {
        if let duplicate { PhotoStore.delete(duplicate.photoFilename) }
        duplicate = nil
        finishIfDone()
    }

    func update(_ transaction: Transaction, with draft: ReceiptDraft) throws {
        let fields = draft.fields(source: PaymentSource(rawValue: transaction.source) ?? .paperReceipt)
        let categoryChanged = draft.category != transaction.category
        try coordinator.update(transaction, with: fields, category: draft.category)
        if categoryChanged { try coordinator.remember(draft.category, for: fields.merchant) }
    }

    func delete(_ transaction: Transaction) throws {
        if toast?.id == transaction.id { toast = nil }
        saved.removeAll { $0.id == transaction.id }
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
