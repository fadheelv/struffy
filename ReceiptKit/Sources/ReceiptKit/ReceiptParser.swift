import Foundation

/// Titik masuk tunggal: baris teks hasil OCR menjadi transaksi, atau alasan ragu.
public enum ReceiptParser {
    public static func parse(
        lines: [String], kind: InputKind, today: Date, calendar: Calendar = .jakarta
    ) -> ParseOutcome {
        let result = PaperReceiptRules.fields(from: lines)
        let reasons = reviewReasons(result.fields, result.totalCandidates, today: today, calendar: calendar)
        return outcome(result.fields, reasons)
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
