import SwiftUI
import WidgetKit

/// Struk bulan ini yang keluar dari mesin. Ukuran sedang menambah transaksi terakhir dan tombol kamera di badan mesinnya.
struct MonthWidgetView: View {
    let entry: MonthEntry
    @Environment(\.widgetFamily) private var family
    /// Di layar utama bernuansa atau bening, iOS menjadikan semua warna satu warna. Kertas putih akan menutupi tulisannya,
    /// jadi di mode itu kertasnya tidak digambar.
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isFlat: Bool { renderingMode != .fullColor }
    private var ink: Color { isFlat ? .primary : Theme.ink }
    private var fadedInk: Color { isFlat ? .secondary : Theme.fadedInk }

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack(spacing: 14) {
                    slip.frame(maxWidth: .infinity)
                    machine.frame(maxWidth: .infinity)
                }
                .padding(.trailing, 16)
            } else {
                slip
            }
        }
        .struffyText()
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: Struk

    private var slip: some View {
        ZStack(alignment: .top) {
            if !isFlat { PrinterSlot().padding(.horizontal, 6).padding(.top, 8) }
            VStack(alignment: .leading, spacing: 0) {
                if let content = entry.content { figures(content) } else { unreadable }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { if !isFlat { TornPaper(tooth: 5).fill(Theme.paper).overlay { PaperCurl() } } }
            .padding(.horizontal, 14)
            .padding(.top, 17)
            .padding(.bottom, 12)
        }
    }

    @ViewBuilder private func figures(_ content: WidgetContent) -> some View {
        Text(content.month).font(.caption.weight(.medium)).foregroundStyle(fadedInk)
        Text(amount(content.total))
            .receiptTotal(size: 38)
            .fontWeight(.heavy)
            .fontWidth(.compressed)
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .privacySensitive()
            .accessibilityLabel(entry.hidesAmounts ? "Nominal disembunyikan" : Rupiah.format(content.total))
        Spacer(minLength: 2)
        Group {
            if content.bars.isEmpty { BlankBarcode(height: 24) } else { BarcodeBars(bars: content.bars).frame(height: 24) }
        }
        .widgetAccentable()
        Spacer(minLength: 4)
        footer(content)
    }

    @ViewBuilder private func footer(_ content: WidgetContent) -> some View {
        if content.pending > 0 {
            Text("\(content.pending) perlu dicek")
                .font(.caption.bold())
                .foregroundStyle(ink)
                .padding(.horizontal, 5)
                .background { if !isFlat { Theme.highlighter } }
        } else {
            Text(content.count == 0 ? "Belum ada struk" : "\(content.count) transaksi")
                .font(.caption)
                .foregroundStyle(fadedInk)
        }
    }

    private var unreadable: some View {
        Text("Data belum bisa dibaca. Buka Struffy untuk mencoba lagi.")
            .font(.footnote.weight(.medium))
            .foregroundStyle(ink)
    }

    // MARK: Badan mesin

    private var machine: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array((entry.content?.recent ?? []).enumerated()), id: \.offset) { _, item in row(item) }
            if entry.content?.recent.isEmpty ?? true {
                Text("Foto struk pertama bulan ini.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isFlat ? .primary : Color.white)
                    .frame(maxHeight: .infinity)
            } else {
                Spacer(minLength: 0)
            }
            Link(destination: WidgetLink.camera) {
                HStack(spacing: 6) {
                    StruffyGlyph(.camera, size: 17)
                    Text("Foto struk").font(.subheadline.bold()).lineLimit(1)
                }
                .foregroundStyle(isFlat ? .primary : Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background {
                    if isFlat { Capsule().strokeBorder(.secondary) } else { Capsule().fill(Theme.paper) }
                }
            }
        }
        .padding(.vertical, 16)
    }

    private func row(_ item: WidgetContent.Item) -> some View {
        HStack(spacing: 8) {
            if isFlat {
                StruffyGlyph(StruffyIcon(category: item.category), size: 20)
            } else {
                CategoryBadge(category: item.category, size: 26)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(item.merchant).font(.caption.weight(.semibold)).lineLimit(1)
                Text(amount(item.amount)).font(.caption).monospacedDigit().lineLimit(1).privacySensitive()
            }
            .foregroundStyle(isFlat ? .primary : Color.white)
        }
        .accessibilityElement(children: .combine)
    }

    private func amount(_ value: Int) -> String { entry.hidesAmounts ? "Rp•••" : Rupiah.format(value) }
}
