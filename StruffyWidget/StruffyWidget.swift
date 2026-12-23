import AppIntents
import OSLog
import ReceiptKit
import SwiftUI
import WidgetKit

@main
struct StruffyWidgets: WidgetBundle {
    var body: some Widget { MonthWidget() }
}

/// Muncul saat widget ditahan lalu Edit Widget dipilih.
struct MonthWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Pengeluaran bulan ini"
    static let description = IntentDescription("Total belanja bulan ini.")

    @Parameter(title: "Sembunyikan nominal", default: false)
    var hidesAmounts: Bool
}

struct MonthEntry: TimelineEntry {
    let date: Date
    /// `nil` kalau datanya tidak bisa dibaca.
    let content: WidgetContent?
    let hidesAmounts: Bool
}

struct MonthProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> MonthEntry {
        MonthEntry(date: .now, content: .sample, hidesAmounts: false)
    }

    func snapshot(for configuration: MonthWidgetIntent, in context: Context) async -> MonthEntry {
        if context.isPreview { return placeholder(in: context) }
        return entries(for: configuration, days: [.now])[0]
    }

    /// Entri kedua untuk tengah malam, supaya totalnya kembali nol saat bulan berganti walau aplikasinya tidak dibuka.
    /// Perubahan lain dikabarkan aplikasi lewat `SharedStore.refreshWidget()`.
    func timeline(for configuration: MonthWidgetIntent, in context: Context) async -> Timeline<MonthEntry> {
        let now = Date.now
        let midnight = Calendar.jakarta.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(86_400)
        return Timeline(entries: entries(for: configuration, days: [now, midnight]), policy: .atEnd)
    }

    private func entries(for configuration: MonthWidgetIntent, days: [Date]) -> [MonthEntry] {
        do {
            return zip(days, try WidgetContent.load(days: days)).map {
                MonthEntry(date: $0, content: $1, hidesAmounts: configuration.hidesAmounts)
            }
        } catch {
            Logger(subsystem: "com.fadhil.struffy", category: "widget").error("\(error)")
            return [MonthEntry(date: days[0], content: nil, hidesAmounts: configuration.hidesAmounts)]
        }
    }
}

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "month", intent: MonthWidgetIntent.self, provider: MonthProvider()) { entry in
            MonthWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Theme.machineLight, Theme.machine], startPoint: .topLeading, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Pengeluaran bulan ini")
        .description("Total belanja dan kode batangnya. Ukuran sedang punya tombol untuk memfoto struk.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

private extension WidgetContent {
    /// Contoh untuk galeri widget.
    static var sample: WidgetContent {
        let rows: [(String, Int, String)] = [
            ("Kopi Kenangan", 26_000, "Makan & Minum"), ("Indomaret", 54_500, "Belanja Harian"), ("SPBU", 150_000, "Transportasi"),
            ("PLN Token", 202_500, "Tagihan"), ("Uniqlo", 299_000, "Belanja Barang"), ("Bakso", 45_000, "Makan & Minum"),
        ]
        return WidgetContent(rows.enumerated().map { index, row in
            Transaction(merchant: row.0, date: .now, total: row.1, category: row.2, source: PaymentSource.paperReceipt.rawValue,
                        createdAt: .now.addingTimeInterval(-Double(index)))
        }, pending: 0)
    }
}

#if DEBUG
#Preview("Kecil", as: .systemSmall) { MonthWidget() } timeline: {
    MonthEntry(date: .now, content: .sample, hidesAmounts: false)
    MonthEntry(date: .now, content: .sample, hidesAmounts: true)
    MonthEntry(date: .now, content: WidgetContent([], pending: 0), hidesAmounts: false)
    MonthEntry(date: .now, content: nil, hidesAmounts: false)
}

#Preview("Sedang", as: .systemMedium) { MonthWidget() } timeline: {
    MonthEntry(date: .now, content: .sample, hidesAmounts: false)
    MonthEntry(date: .now, content: WidgetContent([], pending: 2), hidesAmounts: false)
}
#endif
