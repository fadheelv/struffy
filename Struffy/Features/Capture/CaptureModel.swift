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
        /// Draf di penyimpanan, dihapus setelah hasil ini disimpan atau dibatalkan.
        let draftID: UUID
        /// Mirip transaksi yang sudah ada. Ditandai supaya pengguna tahu.
        let isDuplicate: Bool

        init(_ draft: PendingDraft) {
            fields = draft.fields
            reasons = draft.reasons
            photoFilename = draft.photoFilename
            category = draft.category
            ocrLines = draft.ocrLines
            draftID = draft.id
            isDuplicate = draft.isDuplicate
        }
    }

    /// Satu halaman hasil pindai. Gambarnya baru dibuka saat gilirannya, supaya banyak halaman tidak memenuhi memori.
    typealias Page = @MainActor () -> CGImage?

    struct Batch: Equatable {
        let saved: Int
        let count: Int
        let spent: Int
    }

    private enum Question { case review(Pending), message(String) }

    enum ReviewOutcome { case saved, duplicate }

    private(set) var isReading = false
    private(set) var review: Pending?
    var message: String? { didSet { if message == nil { finishIfDone() } } }
    /// Ada kalau `toast` merangkum beberapa foto sekaligus.
    private(set) var batch: Batch?

    /// Halaman yang belum dibaca, dan posisi halaman yang sedang dibaca. `pageCount` nol berarti tidak ada pemindaian.
    private var pages: [Page] = []
    private(set) var pageNumber = 0
    private(set) var pageCount = 0
    /// Posisi struk yang sedang dicek, kalau ada beberapa.
    private(set) var reviewNumber = 0
    private(set) var reviewCount = 0
    /// Hasil yang perlu dijawab pengguna, ditunda sampai semua halaman terbaca.
    private var questions: [Question] = []
    @ObservationIgnored private var saved: [Transaction] = []
    var toast: Transaction?
    /// Tombol kamera di widget ditekan. Disimpan di sini karena Beranda dibuat ulang kalau Share Extension baru menyimpan sesuatu.
    var wantsCamera = false

    @ObservationIgnored private let coordinator: CaptureCoordinator
    @ObservationIgnored private let drafts: PendingStore

    init(coordinator: CaptureCoordinator, drafts: PendingStore = .shared) {
        self.coordinator = coordinator
        self.drafts = drafts
    }

    /// Membuka draf yang belum dicek satu per satu, kalau layar sedang kosong. Draf datang dari Share Extension,
    /// atau dari aplikasi yang tertutup sebelum semua struk dicek.
    func openSharedDraft() {
        guard !isBusy, !isAsking else { return }
        questions = drafts.all().map { .review(Pending($0)) }
        reviewCount = questions.count
        askNext()
    }

    var isBusy: Bool { isReading || pageCount > 0 || !questions.isEmpty }
    /// Masih ada halaman atau pertanyaan, dan tidak ada yang sedang ditampilkan.
    var canContinue: Bool { !(pages.isEmpty && questions.isEmpty) && !isReading && !isAsking }
    var waitingCount: Int { questions.count }
    private var isAsking: Bool { review != nil || message != nil }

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
            let result = if let image = page() { await read(image, kind: .camera) } else { Question.message(CaptureMessage.failed) }
            if case .message(let text) = result {
                failures.append(pageCount > 1 ? "Foto \(pageNumber): \(text)" : text)
            } else {
                questions.append(result)
                reviewCount += 1
            }
        }
        if !failures.isEmpty { questions.insert(.message(failures.joined(separator: "\n")), at: 0) }
        askNext()
        finishIfDone()
    }

    func capture(_ image: CGImage, kind: InputKind) async {
        guard !isBusy else { return }
        questions = [await read(image, kind: kind)]
        askNext()
    }

    private func read(_ image: CGImage, kind: InputKind) async -> Question {
        isReading = true
        defer { isReading = false }
        do {
            switch try await coordinator.process(image, kind: kind, autoSave: false) {
            case .review(let fields, let reasons, let photo, let category, let lines):
                return keep(PendingDraft(fields: fields, reasons: reasons, photoFilename: photo, category: category,
                                         ocrLines: lines, isDuplicate: false))
            case .duplicate(let fields, let photo, let category, let lines):
                return keep(PendingDraft(fields: fields, reasons: [], photoFilename: photo, category: category,
                                         ocrLines: lines, isDuplicate: true))
            case .rejected(.incomingMoney):
                return .message(CaptureMessage.incomingMoney)
            case .saved:
                assertionFailure("autoSave: false tidak pernah menyimpan")
                return .message(CaptureMessage.failed)
            }
        } catch CaptureError.noText {
            return .message(CaptureMessage.noText)
        } catch {
            log(error)
            return .message(CaptureMessage.failed)
        }
    }

    /// Ditulis ke penyimpanan dulu, supaya struk yang belum dicek tidak hilang kalau aplikasinya tertutup.
    /// Kalau penulisannya gagal, struknya tetap bisa dicek sekarang.
    private func keep(_ draft: PendingDraft) -> Question {
        do { try drafts.save(draft) } catch { log(error) }
        return .review(Pending(draft))
    }

    private func askNext() {
        guard !isAsking, !questions.isEmpty else { return }
        switch questions.removeFirst() {
        case .review(let pending):
            reviewNumber += 1
            review = pending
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
        guard pages.isEmpty, questions.isEmpty, !isReading, !isAsking else { return }
        if let last = saved.last {
            batch = Batch(saved: saved.count, count: pageCount, spent: saved.reduce(0) { $0 + $1.spent })
            toast = last
        }
        saved = []
        (pageNumber, pageCount) = (0, 0)
        (reviewNumber, reviewCount) = (0, 0)
    }

    /// Melempar `CaptureError` kalau isian belum lengkap. Duplikat baru disimpan setelah pengguna setuju.
    func finishReview(_ draft: ReceiptDraft, allowDuplicate: Bool = false) throws -> ReviewOutcome {
        guard let pending = review else { return .saved }
        let fields = draft.fields(source: pending.fields.source)
        if !allowDuplicate, fields.total != nil, try coordinator.isDuplicate(fields) { return .duplicate }
        let transaction = try coordinator.save(
            fields, category: draft.category, photoFilename: pending.photoFilename, ocrLines: pending.ocrLines)
        review = nil
        drafts.remove(pending.draftID)
        didSave(transaction)
        finishIfDone()
        if draft.category != pending.category { try coordinator.remember(draft.category, for: fields.merchant) }
        return .saved
    }

    func cancelReview() {
        if let review {
            PhotoStore.delete(review.photoFilename)
            drafts.remove(review.draftID)
        }
        review = nil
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

    private func log(_ error: Error) {
        Logger(subsystem: "com.fadhil.struffy", category: "capture").error("\(error)")
    }
}
