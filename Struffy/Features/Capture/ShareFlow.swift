import CoreGraphics
import Foundation
import ReceiptKit

/// Pesan yang sama untuk aplikasi dan Share Extension.
enum CaptureMessage {
    static let incomingMoney = "Ini uang masuk atau top-up, jadi tidak dicatat sebagai pengeluaran."
    static let noText = "Teks tidak terbaca. Coba foto ulang dengan cahaya lebih terang."
    static let noAmount = "Nominalnya tidak ketemu di layar ini, jadi tidak ada yang dicatat."
    static let failed = "Gambar tidak bisa diproses. Coba lagi."
}

/// Yang dilakukan Share Extension dan Shortcut pada satu gambar. Dipisah dari layar supaya bisa diuji.
@MainActor
enum ShareFlow {
    /// Share Extension dibatasi memorinya jauh di bawah aplikasi, dan OCR `.accurate`
    /// pada screenshot ukuran penuh bisa melewatinya.
    static let maxPixels = 2048
    static let needsReview = "Perlu dicek. Buka Struffy untuk menyelesaikan."

    /// Mengembalikan pesan untuk pengguna. Hasil yang belum yakin atau duplikat tidak menjadi `Transaction`,
    /// tapi disimpan sebagai draf untuk dibuka di aplikasi. Dengan `autoSave: false`, hasil yang yakin pun menjadi draf,
    /// dan layar tanpa nominal dibuang, karena Shortcut bisa terpicu tanpa sengaja.
    static func handle(
        _ image: CGImage, kind: InputKind, coordinator: CaptureCoordinator, drafts: PendingStore,
        autoSave: Bool = true
    ) async throws -> String {
        defer { SharedStore.refreshWidget() }
        let result: CaptureResult
        do {
            result = try await coordinator.process(image, kind: kind, autoSave: autoSave)
        } catch CaptureError.noText {
            return autoSave ? CaptureMessage.noText : CaptureMessage.noAmount
        }
        switch result {
        case .saved(let transaction):
            SharedStore.markChanged()
            return "Tersimpan: \(transaction.merchant) \(Rupiah.format(transaction.spent))"
        case .rejected(.incomingMoney):
            return CaptureMessage.incomingMoney
        case .review(let fields, let reasons, let photo, let category, let lines):
            if !autoSave, reasons.contains(.totalMissing) {
                PhotoStore.delete(photo)
                return CaptureMessage.noAmount
            }
            try keep(PendingDraft(fields: fields, reasons: reasons, photoFilename: photo, category: category,
                                  ocrLines: lines, isDuplicate: false), in: drafts)
            if reasons.isEmpty, let total = fields.total {
                let name = fields.merchant == ReceiptDraft.unnamedMerchant ? "" : fields.merchant + " "
                return "\(name)\(Rupiah.format(total + (fields.adminFee ?? 0))) siap dicek. Buka Struffy untuk menyimpannya."
            }
        case .duplicate(let fields, let photo, let category, let lines):
            try keep(PendingDraft(fields: fields, reasons: [], photoFilename: photo, category: category,
                                  ocrLines: lines, isDuplicate: true), in: drafts)
        }
        return needsReview
    }

    private static func keep(_ draft: PendingDraft, in drafts: PendingStore) throws {
        do {
            try drafts.save(draft)
        } catch {
            PhotoStore.delete(draft.photoFilename)
            throw error
        }
    }
}
