import Foundation

/// Titik masuk tunggal: baris teks hasil OCR menjadi transaksi, atau alasan ragu.
public enum ReceiptParser {
    public static func parse(
        lines: [String], kind: InputKind, today: Date, calendar: Calendar = .jakarta
    ) -> ParseOutcome {
        switch kind {
        case .camera:
            if PaperReceiptRules.isWalletTopUp(lines) { return .rejected(.incomingMoney) }
            let result = PaperReceiptRules.fields(from: lines)
            return outcome(result.fields, reviewReasons(result.fields, result.totalCandidates, today: today, calendar: calendar))

        case .screenshot:
            if PaymentScreenshotRules.isIncoming(lines) { return .rejected(.incomingMoney) }
            if let source = PaymentScreenshotRules.source(of: lines) {
                let result = PaymentScreenshotRules.fields(from: lines, source: source)
                var reasons = reviewReasons(result.fields, result.totalCandidates, today: today, calendar: calendar)
                if PaymentScreenshotRules.isWalletAccount(result.fields.merchant) { reasons.append(.possibleTopUp) }
                return outcome(result.fields, reasons)
            }
            // Aplikasi tidak dikenal: dibaca dengan aturan kertas, dan selalu minta dicek.
            var result = PaperReceiptRules.fields(from: lines)
            result.fields.source = .unknownScreenshot
            let reasons = reviewReasons(result.fields, result.totalCandidates, today: today, calendar: calendar)
            return .needsReview(result.fields, reasons + [.unknownScreenshotSource])
        }
    }

    private static func outcome(_ fields: ReceiptFields, _ reasons: [ReviewReason]) -> ParseOutcome {
        reasons.isEmpty ? .confident(fields) : .needsReview(fields, reasons)
    }

    private static func reviewReasons(
        _ fields: ReceiptFields, _ totalCandidates: [Int], today: Date, calendar: Calendar
    ) -> [ReviewReason] {
        var reasons: [ReviewReason] = []
        if totalCandidates.isEmpty {
            reasons.append(.totalMissing)
        } else if totalCandidates.count > 1 {
            reasons.append(.totalAmbiguous(totalCandidates))
        }
        if let date = fields.date {
            if ReceiptDateParser.isFuture(date, today: today, calendar: calendar) { reasons.append(.dateInFuture) }
        } else {
            reasons.append(.dateMissing)
        }
        return reasons
    }
}
