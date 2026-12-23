#if DEBUG
import ReceiptKit
import SwiftData
import UIKit

/// Data contoh untuk melihat tampilan dan mengambil screenshot, lewat argumen peluncuran `-contoh`.
/// Disimpan di memori saja, jadi catatan asli di perangkat tidak tersentuh.
@MainActor
enum DemoData {
    static var isEnabled: Bool { CommandLine.arguments.contains("-contoh") }

    /// Draf demo dipisah dari penyimpanan asli, sama seperti transaksinya.
    static let drafts = PendingStore(folder: .temporaryDirectory.appendingPathComponent("demo-\(UUID().uuidString)"))

    static func container(isEmpty: Bool = CommandLine.arguments.contains("-kosong")) throws -> ModelContainer {
        let container = try SharedStore.container(inMemory: true)
        guard !isEmpty else { return container }
        let photo = savePhoto()
        let today = Calendar.jakarta.startOfDay(for: .now)
        // Mundur sekian hari dari hari ini, supaya bulan berjalan selalu terisi.
        let rows: [(Int, String, Int, Int?, String, PaymentSource)] = [
            (0, "Kopi Kenangan", 25_000, 1_000, "Makan & Minum", .gopay),
            (0, "Indomaret Dago", 54_500, nil, "Belanja Harian", .paperReceipt),
            (1, "Warung Bu Tini", 35_200, nil, "Makan & Minum", .paperReceipt),
            (1, "SPBU Pertamina", 150_000, nil, "Transportasi", .paperReceipt),
            (3, "PLN Token", 200_000, 2_500, "Tagihan", .dana),
            (4, "Uniqlo", 299_000, nil, "Belanja Barang", .paperReceipt),
            (5, "Apotek Sehat", 42_000, nil, "Lainnya", .paperReceipt),
            (6, "Alfamart Setiabudi", 78_300, nil, "Belanja Harian", .paperReceipt),
            (6, "Bakso Pak Kumis", 45_000, nil, "Makan & Minum", .ovo),
            (9, "Gojek", 18_000, nil, "Transportasi", .gopay),
            (26, "Superindo", 312_400, nil, "Belanja Harian", .paperReceipt),
            (28, "IndiHome", 385_000, 2_500, "Tagihan", .bank),
            (31, "Marugame Udon", 96_000, nil, "Makan & Minum", .paperReceipt),
            (38, "Superindo", 420_300, nil, "Belanja Harian", .paperReceipt),
            (45, "SPBU Pertamina", 200_000, nil, "Transportasi", .paperReceipt),
            (50, "PLN Token", 300_000, 2_500, "Tagihan", .dana),
        ]
        for (index, row) in rows.enumerated() {
            container.mainContext.insert(Transaction(
                merchant: row.1, date: Calendar.jakarta.date(byAdding: .day, value: -row.0, to: today)!,
                total: row.2, adminFee: row.3, category: row.4, source: row.5.rawValue,
                photoFilename: photo,
                // Isi foto contohnya struk warung ini, jadi struk digitalnya bisa dicocokkan dengan fotonya.
                ocrLines: row.1 == "Warung Bu Tini" ? receiptText.components(separatedBy: "\n") : [row.1.uppercased(), "TOTAL \(row.2)"],
                createdAt: .now.addingTimeInterval(-Double(index))))
        }
        try container.mainContext.save()
        return container
    }

    /// `-ragu` membuka layar Cek hasil. `-tersimpan` memunculkan notifikasi setelah struk tercatat.
    /// `-banyak` memproses beberapa gambar seperti hasil kamera, karena simulator tidak punya kamera.
    static func apply(to model: CaptureModel, in container: ModelContainer) {
        if CommandLine.arguments.contains("-ragu"), let pending = review() { model.showDemo(pending) }
        if CommandLine.arguments.contains("-tersimpan"),
           let saved = try? container.mainContext.fetch(FetchDescriptor<Transaction>()).max(by: { $0.createdAt < $1.createdAt }) {
            model.showDemo(saved)
        }
        if CommandLine.arguments.contains("-banyak") {
            let date = Date.now.formatted(.verbatim(
                "\(day: .twoDigits)/\(month: .twoDigits)/\(year: .defaultDigits)", timeZone: Calendar.jakarta.timeZone, calendar: .jakarta))
            let texts = ["TOKO MAJU\nJl. Contoh No. 2\n\n\(date)\n\nTOTAL      41.000", receiptText,
                         "APOTEK SEHAT\nJl. Contoh No. 3\n\n\(date)\n\nTOTAL      67.500", ""]
            model.scan(texts.map { text in { receiptImage(text).cgImage } })
            Task {
                try? await Task.sleep(for: .seconds(3))
                await model.readPages()
            }
        }
    }

    static func review() -> CaptureModel.Pending? {
        guard let photo = savePhoto() else { return nil }
        return CaptureModel.Pending(PendingDraft(
            fields: ReceiptFields(merchant: "Warung Bu Tini", date: nil, total: nil, adminFee: nil, source: .paperReceipt),
            reasons: [.totalAmbiguous([32_000, 35_200]), .dateMissing],
            photoFilename: photo, category: "Makan & Minum", ocrLines: [], isDuplicate: false))
    }

    /// Selalu file yang sama, supaya peluncuran berulang tidak menumpuk foto.
    private static func savePhoto() -> String? {
        let name = "contoh.jpg"
        try? FileManager.default.createDirectory(at: PhotoStore.folder, withIntermediateDirectories: true)
        guard let data = receiptImage(receiptText).jpegData(compressionQuality: 0.8),
              (try? data.write(to: PhotoStore.url(for: name), options: .atomic)) != nil else { return nil }
        return name
    }

    private static let receiptText = """
    WARUNG BU TINI
    Jl. Contoh No. 1

    Nasi ayam     1   22.000
    Es teh        2   10.000
    ------------------------
    TOTAL             32.000
    PB1 10%            3.200
    GRAND TOTAL       35.200

    Terima kasih
    """

    private static func receiptImage(_ text: String) -> UIImage {
        let size = CGSize(width: 640, height: 640)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(white: 0.97, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            (text as NSString).draw(at: CGPoint(x: 60, y: 60), withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 34, weight: .medium), .foregroundColor: UIColor.black,
            ])
        }
    }
}
#endif
