# Struffy (aplikasi foto struk) — Implementation Plan


**Goal:** Aplikasi iPhone yang mengubah foto struk kertas atau screenshot bukti bayar menjadi catatan pengeluaran. Hasil yang yakin langsung tersimpan, hasil yang ragu dicek pengguna dulu.

**Architecture:** Semua logika baca struk ada di paket Swift `ReceiptKit`, yang menerima baris teks dan mengembalikan `ParseOutcome`. Paket ini diuji dengan `swift test` tanpa simulator. Aplikasi SwiftUI `Struffy` membungkus kamera, OCR Vision, SwiftData, dan Share Extension di sekitar paket itu.

**Tech Stack:** Swift 5.10+, SwiftUI, SwiftData, Vision, VisionKit, PhotosUI, XCTest, XcodeGen untuk membuat proyek Xcode.

**Spec:** `docs/superpowers/specs/2026-12-22-foto-struk-design.md`

**Revisi 22 Des 2026.** Semua contoh test di Task 1–8 sudah dicoba dengan implementasi percobaan di Swift 5.10 (Linux) dan lulus. Perubahan dari versi pertama:
- Task 7 baru: blok OCR yang sebaris digabung dulu (`LineAssembler`), OCR dipindah ke target `ReceiptOCR`, dan ada alat Mac `receipt-ocr` untuk membuat fixture. Task lama 7–13 menjadi 8–14, dan titik review pindah ke akhir Task 8.
- Task 5: total screenshot = total bayar dikurangi biaya admin, supaya diskon terhitung. "Sumber dana" tidak lagi terbaca sebagai DANA.
- Task 4: nama toko melewati baris tanggal dan baris total, sehingga `testEmptyMerchant` bisa lulus. Label tanpa angka (`TOTAL :`, `TOTAL BELANJA`) mengambil angka dari baris berikutnya. Baris pajak tidak jadi kandidat total.
- Task 1: `ReceiptFields` dan `TextBox` punya `public init`.
- Task 8: uji akurasi menghitung hasil yakin tapi salah.
- Task 9: App Group dipasang bersama penyimpanan, dengan cadangan folder aplikasi. Task 13: gambar dikecilkan sebelum OCR di Share Extension.
- Task 6: kata kunci kategori dicocokkan per kata utuh.

## Global Constraints

- iOS 17.0 minimum.
- Tanpa jaringan dan tanpa server. Tidak ada kode yang membuat permintaan HTTP.
- Hanya framework Apple, tanpa dependensi pihak ketiga. XcodeGen hanya alat build, tidak ikut ke aplikasi.
- Nominal disimpan sebagai `Int` rupiah, tanpa `Double` untuk uang.
- Teks UI dalam bahasa Indonesia. Mata uang ditampilkan dengan locale `id_ID`, contohnya `Rp54.500`.
- Toko kosong diisi `"Tanpa nama"`. Kategori tanpa kecocokan diisi `"Lainnya"`.
- Transaksi tidak boleh tersimpan tanpa total.
- Zona waktu acuan "hari ini" adalah `Asia/Jakarta`.
- Nama kerja aplikasi `Struffy`, bundle id `com.fadhil.struffy`. Keduanya bisa diganti sebelum rilis.

## Review Focus

1. **Label dan angka total di baris terpisah** (`TOTAL` lalu `54.500` di baris berikutnya, hal yang umum pada OCR). Total harus tetap terbaca. Diuji di Task 4.
2. **Baris "Total Item 3" atau "Total Qty"**. Angka itu bukan uang, jadi tidak boleh jadi kandidat total. Diuji di Task 4.
3. **Nominal dengan desimal** (`54.500,00`, `Rp54,500.00`). Harus dibaca 54500, bukan 5450000. Diuji di Task 2.
4. **Nilai yang sama di "Total" dan "Grand Total"**. Ini satu kandidat, bukan ambigu. Diuji di Task 4.
5. **Tanggal dengan tahun dua digit atau nama bulan** (`22/12/26`, `22 Des 2026`, `22 Dec 2026`). Harus terbaca. Diuji di Task 3.
6. **Label dan angka di kolom berbeda.** Vision sering membaca `TOTAL` dan `7.500` sebagai dua blok terpisah, dan blok angka bisa sedikit lebih tinggi dari labelnya. Kalau blok hanya diurutkan dari atas ke bawah, `TOTAL` bisa berpasangan dengan angka `TUNAI`. Blok yang sebaris harus digabung dulu. Diuji di Task 7.
7. **Diskon di screenshot.** Nominal Rp25.000 dengan total bayar Rp20.000 karena promo harus tercatat 20.000. Diuji di Task 5.
8. **Hasil yakin tapi salah.** Ini risiko utama di spesifikasi, jadi uji akurasi menghitungnya terpisah dan gagal kalau jumlahnya naik. Diuji di Task 8.

---

## Struktur file

```
struffy/
  project.yml                          XcodeGen: target Struffy, StruffyTests, StruffyShare
  ReceiptKit/
    Package.swift
    Sources/ReceiptKit/
      Types.swift                      ParseOutcome, ReceiptFields, alasan ragu/tolak
      RupiahParser.swift
      ReceiptDateParser.swift
      PaperReceiptRules.swift
      PaymentScreenshotRules.swift
      ReceiptParser.swift              titik masuk tunggal
      LineAssembler.swift              menggabung blok OCR yang sebaris
      Categorizer.swift
      DuplicateCheck.swift
    Sources/ReceiptOCR/
      VisionTextRecognizer.swift       Vision, dipakai aplikasi dan receipt-ocr
    Sources/receipt-ocr/
      main.swift                       alat Mac: foto atau screenshot jadi fixture
    Tests/ReceiptKitTests/
      RupiahParserTests.swift
      ReceiptDateParserTests.swift
      PaperReceiptTests.swift
      PaymentScreenshotTests.swift
      CategorizerTests.swift
      LineAssemblerTests.swift
      AccuracyTests.swift
      Fixtures/                        <nama>.txt + <nama>.json, baseline.json
  Struffy/
    App/StruffyApp.swift
    Models/Transaction.swift, MerchantCategory.swift
    Services/PhotoStore.swift, SharedStore.swift
    Features/Capture/CaptureCoordinator.swift, DocumentScannerView.swift, ReviewView.swift, SavedToast.swift
    Features/Home/HomeView.swift
    Features/Detail/DetailView.swift
    Features/Summary/SummaryView.swift
    Formatting/Rupiah.swift
  StruffyTests/CaptureCoordinatorTests.swift, SummaryTests.swift
  StruffyShare/ShareViewController.swift
  Struffy.entitlements, StruffyShare.entitlements   App Group, dibuat di Task 9
  README.md
```

---

### Task 1: Kerangka repo dan build hijau

**Files:**
- Create: `ReceiptKit/Package.swift`, `ReceiptKit/Sources/ReceiptKit/Types.swift`, `ReceiptKit/Tests/ReceiptKitTests/SmokeTests.swift`
- Create: `project.yml`, `Struffy/App/StruffyApp.swift`, `StruffyTests/SmokeTests.swift`, `.gitignore`

**Interfaces:**
- Produces (di `Types.swift`, dipakai semua task berikutnya):

```swift
public enum InputKind: Equatable { case camera, screenshot }

public enum PaymentSource: String, Codable, Equatable {
    case paperReceipt, gopay, dana, ovo, shopeepay, bank, unknownScreenshot
}

public struct ReceiptFields: Equatable, Codable {
    public var merchant: String            // tidak pernah kosong; "Tanpa nama" bila tak terbaca
    public var date: DateComponents?       // year, month, day
    public var total: Int?                 // rupiah
    public var adminFee: Int?              // rupiah, hanya screenshot
    public var source: PaymentSource
    public init(merchant: String, date: DateComponents?, total: Int?, adminFee: Int?, source: PaymentSource)
}

public enum ReviewReason: Equatable, Codable {
    case totalMissing, totalAmbiguous([Int]), dateMissing, dateInFuture, unknownScreenshotSource
}

public enum RejectReason: Equatable { case incomingMoney }

public enum ParseOutcome: Equatable {
    case confident(ReceiptFields)
    case needsReview(ReceiptFields, [ReviewReason])
    case rejected(RejectReason)
}

public extension Calendar { static var jakarta: Calendar }  // gregorian, TimeZone "Asia/Jakarta"

/// Satu blok teks hasil OCR. Koordinat dinormalisasi 0–1 dengan asal di kiri atas.
public struct TextBox: Equatable {
    public var text: String
    public var minX: Double; public var minY: Double; public var maxX: Double; public var maxY: Double
    public init(text: String, minX: Double, minY: Double, maxX: Double, maxY: Double)
}
```

Struct `public` di Swift tidak mendapat initializer memberwise yang `public`, jadi `init` di atas wajib ditulis. Tanpanya aplikasi tidak bisa membuat `ReceiptFields` dari layar Cek hasil.

- [x] **Step 1:** `git init`. Buat `Package.swift` (swift-tools-version 5.10, platform iOS 17 dan macOS 14, library `ReceiptKit`, test target `ReceiptKitTests` dengan resource `.copy("Fixtures")`). Tambahkan `.gitignore` untuk Xcode (`*.xcodeproj`, `DerivedData`, `.build`).
- [x] **Step 2:** Tulis `SmokeTests.testCalendarIsJakarta`: `XCTAssertEqual(Calendar.jakarta.timeZone.identifier, "Asia/Jakarta")`. Test di `ReceiptKitTests` memakai `@testable import ReceiptKit` karena beberapa aturan bersifat internal.
- [x] **Step 3:** Jalankan `swift test --package-path ReceiptKit`. Expected: FAIL (`jakarta` belum ada).
- [x] **Step 4:** Isi `Types.swift` sesuai blok Interfaces di atas.
- [x] **Step 5:** Jalankan `swift test --package-path ReceiptKit`. Expected: PASS.
- [x] **Step 6:** Buat `project.yml`. Target `Struffy` (iOS 17, SwiftUI, dependensi lokal `ReceiptKit`, `INFOPLIST_KEY_NSCameraUsageDescription = "Kamera dipakai untuk memfoto struk."`) dan `StruffyTests` (unit test, host `Struffy`). `StruffyApp.swift` cukup menampilkan `Text("Struffy")`. `StruffyTests/SmokeTests` memastikan `import ReceiptKit` bisa dipakai.
- [x] **Step 7:** Jalankan `brew install xcodegen` (kalau belum ada), `xcodegen generate`, lalu `xcodebuild test -scheme Struffy -destination "platform=iOS Simulator,name=<iPhone yang ada di xcrun simctl list devices available>"`. Expected: `** TEST SUCCEEDED **`.
- [x] **Step 8:** Commit `chore: scaffold ReceiptKit and Struffy app`.

---

### Task 2: Membaca nominal rupiah

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/RupiahParser.swift`
- Test: `ReceiptKit/Tests/ReceiptKitTests/RupiahParserTests.swift`

**Interfaces:**
- Produces: `public enum RupiahParser { public static func parse(_ text: String) -> Int?; public static func isAmountOnly(_ line: String) -> Bool }`.
  - `parse` mengembalikan nominal pertama dalam string, atau `nil` kalau tidak ada angka.
  - `isAmountOnly` benar kalau baris hanya berisi nominal, dengan atau tanpa `Rp`. Dipakai saat angka ada di baris setelah label.

- [x] **Step 1: Tulis test yang gagal**

```swift
func testFormats() {
    XCTAssertEqual(RupiahParser.parse("54.500"), 54500)
    XCTAssertEqual(RupiahParser.parse("54,500"), 54500)
    XCTAssertEqual(RupiahParser.parse("Rp 54.500"), 54500)
    XCTAssertEqual(RupiahParser.parse("Rp54.500"), 54500)
    XCTAssertEqual(RupiahParser.parse("TOTAL : 1.254.000"), 1254000)
    XCTAssertEqual(RupiahParser.parse("8000"), 8000)
}
func testDecimalSuffixIsDropped() {              // Review Focus 3
    XCTAssertEqual(RupiahParser.parse("54.500,00"), 54500)
    XCTAssertEqual(RupiahParser.parse("Rp54,500.00"), 54500)
}
func testNoNumber() { XCTAssertNil(RupiahParser.parse("TOTAL")) }
func testAmountOnly() {
    XCTAssertTrue(RupiahParser.isAmountOnly(" Rp 54.500 "))
    XCTAssertTrue(RupiahParser.isAmountOnly("54.500,00"))
    XCTAssertFalse(RupiahParser.isAmountOnly("TUNAI 10.000"))
}
```

- [x] **Step 2:** `swift test --package-path ReceiptKit --filter RupiahParserTests`. Expected: FAIL.
- [x] **Step 3: Implementasi.** Ambil token angka pertama yang cocok dengan `\d[\d.,]*\d|\d`. Kalau token diakhiri pemisah (`.` atau `,`) yang diikuti tepat 2 digit, buang bagian itu karena itu desimal. Pemisah lain yang diikuti 3 digit dianggap pemisah ribuan dan dibuang. Sisanya di-parse sebagai `Int`. `isAmountOnly` cocok dengan `^(rp\.?)?\s*\d[\d.,]*$` setelah di-trim, tidak peka huruf besar.
- [x] **Step 4:** Jalankan test yang sama. Expected: PASS.
- [x] **Step 5:** Commit `feat(receiptkit): parse rupiah amounts`.

---

### Task 3: Membaca tanggal

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/ReceiptDateParser.swift`
- Test: `ReceiptKit/Tests/ReceiptKitTests/ReceiptDateParserTests.swift`

**Interfaces:**
- Produces:
  - `public enum ReceiptDateParser { public static func parse(_ text: String) -> DateComponents? }` mengembalikan year, month, day dari tanggal pertama dalam teks. Tanggal yang tidak valid (misalnya 31/02) mengembalikan `nil`.
  - `public static func isFuture(_ c: DateComponents, today: Date, calendar: Calendar = .jakarta) -> Bool`

- [x] **Step 1: Tulis test yang gagal**

```swift
func testNumericFormats() {
    XCTAssertEqual(ReceiptDateParser.parse("22/12/2026 14:03"), DateComponents(year: 2026, month: 12, day: 22))
    XCTAssertEqual(ReceiptDateParser.parse("22-12-2026"), DateComponents(year: 2026, month: 12, day: 22))
    XCTAssertEqual(ReceiptDateParser.parse("22.12.2026"), DateComponents(year: 2026, month: 12, day: 22))
}
func testShortYearAndMonthNames() {              // Review Focus 5
    XCTAssertEqual(ReceiptDateParser.parse("22/12/26"), DateComponents(year: 2026, month: 12, day: 22))
    XCTAssertEqual(ReceiptDateParser.parse("22 Des 2026, 14:03"), DateComponents(year: 2026, month: 12, day: 22))
    XCTAssertEqual(ReceiptDateParser.parse("22 Dec 2026"), DateComponents(year: 2026, month: 12, day: 22))
    XCTAssertEqual(ReceiptDateParser.parse("3 Agustus 2026"), DateComponents(year: 2026, month: 8, day: 3))
}
func testInvalidDate() { XCTAssertNil(ReceiptDateParser.parse("31/02/2026")) }
func testFuture() {
    let today = Calendar.jakarta.date(from: DateComponents(year: 2026, month: 12, day: 22))!
    XCTAssertTrue(ReceiptDateParser.isFuture(DateComponents(year: 2026, month: 12, day: 23), today: today))
    XCTAssertFalse(ReceiptDateParser.isFuture(DateComponents(year: 2026, month: 12, day: 22), today: today))
}
```

- [x] **Step 2:** `swift test --package-path ReceiptKit --filter ReceiptDateParserTests`. Expected: FAIL.
- [x] **Step 3: Implementasi.** Urutannya hari-bulan-tahun, dengan pemisah `/`, `-`, atau `.`. Tahun dua digit dibaca 20yy. Nama bulan dalam bahasa Indonesia dan Inggris, lengkap maupun 3 huruf (jan, feb, mar, apr, mei/may, jun, jul, agu/agt/aug, sep, okt/oct, nov, des/dec), tidak peka huruf besar. Validasi dengan `Calendar.jakarta.date(from:)` dan cek round-trip hari.
- [x] **Step 4:** Jalankan test yang sama. Expected: PASS.
- [x] **Step 5:** Commit `feat(receiptkit): parse receipt dates`.

---

### Task 4: Aturan struk kertas dan titik masuk parser

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/PaperReceiptRules.swift`, `ReceiptKit/Sources/ReceiptKit/ReceiptParser.swift`
- Test: `ReceiptKit/Tests/ReceiptKitTests/PaperReceiptTests.swift`

**Interfaces:**
- Consumes: `RupiahParser.parse`, `ReceiptDateParser.parse/isFuture`, tipe dari Task 1.
- Produces:
  - `enum PaperReceiptRules { static func fields(from lines: [String]) -> (fields: ReceiptFields, totalCandidates: [Int]) }` (internal, `source = .paperReceipt`)
  - `public enum ReceiptParser { public static func parse(lines: [String], kind: InputKind, today: Date, calendar: Calendar = .jakarta) -> ParseOutcome }`

- [x] **Step 1: Tulis test yang gagal.** Helper `parse(_ text: String) -> ParseOutcome` memecah teks per baris, memakai `kind: .camera` dan `today` = 2026-12-22 Jakarta.

```swift
let indomaret = """
INDOMARET JL. MERDEKA 12
22/12/2026 14:03
INDOMIE GORENG      3.500
AQUA 600ML          4.000
SUBTOTAL            7.500
TOTAL               7.500
TUNAI              10.000
KEMBALI             2.500
"""
func testConfidentReceipt() {
    XCTAssertEqual(parse(indomaret), .confident(ReceiptFields(
        merchant: "INDOMARET JL. MERDEKA 12", date: DateComponents(year: 2026, month: 12, day: 22),
        total: 7500, adminFee: nil, source: .paperReceipt)))
}
func testLabelAndAmountOnSeparateLines() {       // Review Focus 1
    guard case .confident(let f) = parse("KOPI KENANGAN\n22/12/2026\nTOTAL\nRp 54.500") else { return XCTFail() }
    XCTAssertEqual(f.total, 54500)
}
func testLabelWithoutNumberUsesNextLine() {
    for t in ["TOKO A\n22/12/2026\nTOTAL :\n54.500", "TOKO A\n22/12/2026\nTOTAL BELANJA\nRp 54.500"] {
        guard case .confident(let f) = parse(t) else { return XCTFail(t) }
        XCTAssertEqual(f.total, 54500)
    }
}
func testItemCountIsNotTotal() {                 // Review Focus 2
    guard case .confident(let f) = parse("WARUNG BU SRI\n22/12/2026\nTOTAL ITEM 3\nTOTAL QTY 5\nTOTAL 45.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 45000)
}
func testTaxLineIsNotTotal() {
    guard case .confident(let f) = parse("TOKO A\n22/12/2026\nTOTAL PPN 4.500\nTOTAL 45.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 45000)
}
func testSameValueTwiceIsNotAmbiguous() {        // Review Focus 4
    guard case .confident(let f) = parse("TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 20.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 20000)
}
func testTwoDifferentTotalsNeedReview() {
    guard case .needsReview(_, let r) = parse("TOKO A\n22/12/2026\nTOTAL 20.000\nGRAND TOTAL 22.000") else { return XCTFail() }
    XCTAssertEqual(r, [.totalAmbiguous([20000, 22000])])
}
func testMissingTotalAndDate() {
    guard case .needsReview(let f, let r) = parse("TOKO A\nterima kasih") else { return XCTFail() }
    XCTAssertNil(f.total); XCTAssertEqual(r, [.totalMissing, .dateMissing])
}
func testFutureDate() {
    guard case .needsReview(_, let r) = parse("TOKO A\n23/12/2026\nTOTAL 5.000") else { return XCTFail() }
    XCTAssertEqual(r, [.dateInFuture])
}
func testEmptyMerchant() {
    guard case .confident(let f) = parse("12345\n22/12/2026\nTOTAL 5.000") else { return XCTFail() }
    XCTAssertEqual(f.merchant, "Tanpa nama")
}
func testDateWithMonthNameIsNotMerchant() {
    guard case .confident(let f) = parse("22 Des 2026\nTOKO A\nTOTAL 5.000") else { return XCTFail() }
    XCTAssertEqual(f.merchant, "TOKO A")
}
```

- [x] **Step 2:** `swift test --package-path ReceiptKit --filter PaperReceiptTests`. Expected: FAIL.
- [x] **Step 3: Implementasi `PaperReceiptRules.fields(from:)`.**
  - Baris total: cocok dengan `(?i)\b(grand\s*total|total)\b` dan tidak mengandung `(?i)sub\s*total|tunai|cash|kembali|change|item|qty|hemat|diskon|ppn|pajak|tax|poin|point`.
  - Angkanya diambil dari sisa baris setelah label. Kalau sisa baris tidak berisi angka (kosong, hanya `:`, atau kata seperti `BELANJA`), pakai baris berikutnya bila `RupiahParser.isAmountOnly` benar untuk baris itu. Fungsi `value(after:at:in:)` ini dipakai ulang di Task 5.
  - Kandidat total adalah nilai unik, urut naik.
  - Tanggal diambil dari baris pertama yang terbaca `ReceiptDateParser`.
  - Toko diambil dari baris pertama yang mengandung minimal 2 huruf, bukan baris total, dan tidak terbaca sebagai tanggal, lalu di-trim. Kalau tidak ada, `"Tanpa nama"`. Tanpa dua pengecualian itu, `testEmptyMerchant` menghasilkan `"TOTAL 5.000"` dan `22 Des 2026` bisa jadi nama toko.
- [x] **Step 4: Implementasi `ReceiptParser.parse` untuk `.camera`.** Total diisi hanya kalau ada tepat satu kandidat. Alasan ragu diurutkan: `totalMissing` atau `totalAmbiguous(kandidat)`, lalu `dateMissing` atau `dateInFuture`. Tanpa alasan berarti `.confident`, ada alasan berarti `.needsReview`. Cabang `.screenshot` sementara memanggil aturan kertas; diganti di Task 5.
- [x] **Step 5:** Jalankan test yang sama. Expected: PASS.
- [x] **Step 6:** Commit `feat(receiptkit): paper receipt rules`.

---

### Task 5: Aturan screenshot bukti bayar

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/PaymentScreenshotRules.swift`
- Modify: `ReceiptKit/Sources/ReceiptKit/ReceiptParser.swift` (cabang `.screenshot`)
- Test: `ReceiptKit/Tests/ReceiptKitTests/PaymentScreenshotTests.swift`

**Interfaces:**
- Consumes: Task 2–4.
- Produces (internal): `enum PaymentScreenshotRules { static func source(of lines: [String]) -> PaymentSource?; static func isIncoming(_ lines: [String]) -> Bool; static func fields(from lines: [String], source: PaymentSource) -> (fields: ReceiptFields, totalCandidates: [Int]) }`

- [x] **Step 1: Tulis test yang gagal.** Helper memakai `kind: .screenshot`.

```swift
func testGoPayWithAdminFee() {
    let s = "GoPay\nPembayaran berhasil\n22 Des 2026, 14:03\nMerchant\nKopi Kenangan Sudirman\nNominal\nRp25.000\nBiaya admin\nRp1.000\nTotal bayar\nRp26.000"
    XCTAssertEqual(parse(s), .confident(ReceiptFields(merchant: "Kopi Kenangan Sudirman",
        date: DateComponents(year: 2026, month: 12, day: 22), total: 25000, adminFee: 1000, source: .gopay)))
}
func testTotalBayarOnlyMinusAdmin() {
    guard case .confident(let f) = parse("DANA\n22/12/2026\nPenerima: Toko Budi\nBiaya layanan Rp500\nTotal bayar Rp10.500") else { return XCTFail() }
    XCTAssertEqual(f.total, 10000); XCTAssertEqual(f.adminFee, 500); XCTAssertEqual(f.merchant, "Toko Budi")
}
func testDiscountUsesAmountPaid() {             // Review Focus 7
    guard case .confident(let f) = parse("ShopeePay\n22/12/2026\nMerchant: Bakso Pak Kumis\nNominal Rp25.000\nDiskon -Rp5.000\nTotal bayar Rp20.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 20000); XCTAssertNil(f.adminFee)
}
func testTotalDiscountLineIsNotAmountPaid() {
    guard case .confident(let f) = parse("GoPay\n22/12/2026\nMerchant: Toko A\nTotal diskon Rp5.000\nTotal bayar Rp20.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 20000)
}
func testNominalOnly() {
    guard case .confident(let f) = parse("OVO\n22/12/2026\nMerchant: Warung Sate\nNominal Rp30.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 30000)
}
func testSumberDanaIsNotDana() {
    guard case .confident(let f) = parse("BCA\nTransfer berhasil\n22/12/2026\nSumber dana\nTabungan\nTujuan\nToko Budi\nJumlah Rp50.000") else { return XCTFail() }
    XCTAssertEqual(f.source, .bank); XCTAssertEqual(f.merchant, "Toko Budi")
}
func testIncomingIsRejected() {
    XCTAssertEqual(parse("OVO\nTop Up berhasil\n22/12/2026\nNominal Rp100.000"), .rejected(.incomingMoney))
    XCTAssertEqual(parse("BCA\nTransfer masuk\n22/12/2026\nJumlah Rp50.000"), .rejected(.incomingMoney))
}
func testUnknownSourceFallsBackAndNeedsReview() {
    guard case .needsReview(let f, let r) = parse("Aplikasi X\n22/12/2026\nTOTAL 15.000") else { return XCTFail() }
    XCTAssertEqual(f.total, 15000); XCTAssertEqual(f.source, .unknownScreenshot)
    XCTAssertEqual(r, [.unknownScreenshotSource])
}
```

- [x] **Step 2:** `swift test --package-path ReceiptKit --filter PaymentScreenshotTests`. Expected: FAIL.
- [x] **Step 3: Implementasi.**
  - Sumber dicek berurutan, tidak peka huruf besar, per kata utuh: `gopay`, `shopeepay`, `ovo`, `dana`, lalu bank (`bca`, `mandiri`, `livin`, `bri`, `brimo`, `bni`, `jenius`, `seabank`, `blu`). Sebelum dicek, hapus frasa `sumber dana`, `dana masuk`, dan `dana keluar`, karena frasa itu muncul di bukti transfer bank dan bukan berarti aplikasi DANA.
  - Uang masuk: `top up|topup|isi saldo|dana masuk|uang masuk|transfer masuk|terima uang|diterima dari|rekening sendiri|pindah saldo`.
  - Tiga angka dibaca dengan `value(after:at:in:)` dari Task 4, dari baris yang sama atau baris berikutnya: total bayar (label `total bayar|total pembayaran|total`, kecuali baris yang cocok dengan daftar pengecualian total di Task 4 seperti `Total diskon`), biaya admin (`biaya admin|biaya layanan|admin fee`), dan nominal (`nominal|jumlah`).
  - Total = total bayar dikurangi biaya admin bila ada. Nominal hanya dipakai kalau tidak ada total bayar. Dengan urutan ini diskon dan promo ikut terhitung, karena yang dicatat adalah uang yang benar-benar keluar.
  - Toko: nilai setelah label `nama merchant|merchant|penerima|tujuan|ke` yang ada di awal baris, di baris yang sama setelah `:` atau di baris berikutnya. Kalau tidak ada, `"Tanpa nama"`.
- [x] **Step 4: Cabang `.screenshot` di `ReceiptParser`.** Uang masuk langsung `.rejected(.incomingMoney)`. Sumber dikenal memakai aturan screenshot dengan aturan ragu yang sama seperti Task 4. Sumber tidak dikenal memakai aturan kertas dengan `source = .unknownScreenshot`, ditambah `.unknownScreenshotSource` di akhir daftar alasan, sehingga hasilnya selalu `.needsReview`.
- [x] **Step 5:** Jalankan semua test paket. Expected: PASS.
- [x] **Step 6:** Commit `feat(receiptkit): payment screenshot rules`.

---

### Task 6: Kategori dan deteksi duplikat

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/Categorizer.swift`, `ReceiptKit/Sources/ReceiptKit/DuplicateCheck.swift`
- Test: `ReceiptKit/Tests/ReceiptKitTests/CategorizerTests.swift`

**Interfaces:**
- Produces:
  - `public struct Categorizer { public static let all: [String]; public init(memory: [String: String]); public func category(for merchant: String) -> String; public static func key(for merchant: String) -> String }`
  - `public enum DuplicateCheck { public static func isDuplicate(_ f: ReceiptFields, among existing: [ReceiptFields]) -> Bool }`

- [x] **Step 1: Tulis test yang gagal.**

```swift
func testKeywords() {
    let c = Categorizer(memory: [:])
    XCTAssertEqual(c.category(for: "INDOMARET JL. MERDEKA"), "Belanja Harian")
    XCTAssertEqual(c.category(for: "Kopi Kenangan"), "Makan & Minum")
    XCTAssertEqual(c.category(for: "SPBU PERTAMINA 34.123"), "Transportasi")
    XCTAssertEqual(c.category(for: "PLN Prabayar"), "Tagihan")
    XCTAssertEqual(c.category(for: "Toko Budi"), "Lainnya")
    XCTAssertEqual(c.category(for: "Apotek Tolong"), "Lainnya")   // "tol" harus kata utuh
}
func testMemoryWins() {
    let c = Categorizer(memory: [Categorizer.key(for: "Toko Budi"): "Belanja Harian"])
    XCTAssertEqual(c.category(for: "  TOKO BUDI "), "Belanja Harian")
}
func testDuplicate() {
    let a = ReceiptFields(merchant: "Toko A", date: DateComponents(year: 2026, month: 12, day: 22), total: 5000, adminFee: nil, source: .paperReceipt)
    var b = a; b.merchant = "TOKO A "
    XCTAssertTrue(DuplicateCheck.isDuplicate(b, among: [a]))
    b.total = 6000
    XCTAssertFalse(DuplicateCheck.isDuplicate(b, among: [a]))
}
```

- [x] **Step 2:** Jalankan `--filter CategorizerTests`. Expected: FAIL.
- [x] **Step 3: Implementasi.**
  - `all` berisi `["Makan & Minum", "Belanja Harian", "Transportasi", "Tagihan", "Lainnya"]`.
  - `key` = lowercase, trim, spasi ganda diringkas.
  - Kata kunci dicocokkan per kata utuh, tidak peka huruf besar (keputusan pengembang, bisa ditambah): Belanja Harian `indomaret|alfamart|alfamidi|superindo|hypermart|lotte mart`; Makan & Minum `kopi|cafe|coffee|resto|warung|bakso|mcd|kfc|starbucks|kenangan|janji jiwa`; Transportasi `spbu|pertamina|shell|grab|gojek|krl|mrt|parkir|tol`; Tagihan `pln|pdam|indihome|telkomsel|bpjs`.
  - Duplikat kalau `key(merchant)`, tanggal, dan total sama persis.
- [x] **Step 4:** Jalankan test. Expected: PASS.
- [x] **Step 5:** Commit `feat(receiptkit): categorizer and duplicate check`.

---

### Task 7: Menyusun baris OCR dan alat fixture di Mac

Task ini memindahkan OCR ke dalam paket supaya dua hal bisa dikerjakan sebelum ada aplikasi: menguji cara blok OCR digabung, dan mengubah foto struk asli menjadi fixture di Mac.

**Files:**
- Create: `ReceiptKit/Sources/ReceiptKit/LineAssembler.swift`, `ReceiptKit/Tests/ReceiptKitTests/LineAssemblerTests.swift`
- Create: `ReceiptKit/Sources/ReceiptOCR/VisionTextRecognizer.swift`, `ReceiptKit/Sources/receipt-ocr/main.swift`
- Modify: `ReceiptKit/Package.swift` (library `ReceiptOCR`, executable `receipt-ocr`)

**Interfaces:**
- Produces:
  - `public enum LineAssembler { public static func lines(from boxes: [TextBox]) -> [String] }` di `ReceiptKit`, tanpa Vision, sehingga bisa diuji dengan `swift test`.
  - Di target `ReceiptOCR` (bergantung pada `ReceiptKit` dan Vision): `public protocol TextRecognizing { func lines(in image: CGImage) async throws -> [String] }` dan `public struct VisionTextRecognizer: TextRecognizing`.
  - Executable `receipt-ocr` khusus macOS: `swift run --package-path ReceiptKit receipt-ocr <gambar> [--kind camera|screenshot] [--fixture <nama>]`.

- [x] **Step 1: Tulis test yang gagal** di `LineAssemblerTests`:

```swift
func testSameRowBlocksAreJoinedLeftToRight() {   // Review Focus 6
    // Kolom label dan kolom angka terbaca sebagai blok terpisah, angka sedikit lebih tinggi.
    let boxes = [TextBox(text: "SUBTOTAL", minX: 0.05, minY: 0.500, maxX: 0.3, maxY: 0.520),
                 TextBox(text: "TOTAL",    minX: 0.05, minY: 0.530, maxX: 0.2, maxY: 0.550),
                 TextBox(text: "TUNAI",    minX: 0.05, minY: 0.560, maxX: 0.2, maxY: 0.580),
                 TextBox(text: "10.000",   minX: 0.70, minY: 0.556, maxX: 0.9, maxY: 0.576),
                 TextBox(text: "7.500",    minX: 0.70, minY: 0.496, maxX: 0.9, maxY: 0.516),
                 TextBox(text: "7.500",    minX: 0.70, minY: 0.526, maxX: 0.9, maxY: 0.546)]
    XCTAssertEqual(LineAssembler.lines(from: boxes), ["SUBTOTAL 7.500", "TOTAL 7.500", "TUNAI 10.000"])
}
func testSeparateRowsStaySeparate() {
    let boxes = [TextBox(text: "TOTAL", minX: 0.05, minY: 0.50, maxX: 0.2, maxY: 0.52),
                 TextBox(text: "Rp 54.500", minX: 0.05, minY: 0.53, maxX: 0.3, maxY: 0.55)]
    XCTAssertEqual(LineAssembler.lines(from: boxes), ["TOTAL", "Rp 54.500"])
}
```

- [x] **Step 2:** `swift test --package-path ReceiptKit --filter LineAssemblerTests`. Expected: FAIL.
- [x] **Step 3: Implementasi `LineAssembler`.** Urutkan kotak menurut titik tengah vertikal. Kotak masuk ke baris yang sudah ada kalau tumpang-tindih vertikalnya dengan salah satu kotak di baris itu minimal setengah tinggi kotak yang lebih pendek. Kalau tidak, kotak membuka baris baru. Tiap baris diurutkan menurut `minX` lalu digabung dengan satu spasi.
- [x] **Step 4:** Jalankan test yang sama. Expected: PASS.
- [x] **Step 5: `VisionTextRecognizer`.** Memakai `VNRecognizeTextRequest` dengan `.accurate` dan language correction. Bahasa `["id-ID", "en-US"]` yang ada di `supportedRecognitionLanguages()`; kalau `id-ID` tidak tersedia, pakai `en-US` saja. Ambil `topCandidates(1)` tiap observasi, ubah `boundingBox` (asal kiri bawah) menjadi `TextBox` (asal kiri atas, `minY = 1 - maxY`), lalu kembalikan `LineAssembler.lines(from:)`.
- [x] **Step 6: `receipt-ocr`.** Seluruh `main.swift` dibungkus `#if os(macOS)`. Alat ini membaca JPG, PNG, atau HEIC lewat ImageIO, dan halaman pertama PDF lewat PDFKit, supaya hasil **Pindai Dokumen** dari app Files di iPhone bisa dipakai. Alat ini mencetak baris OCR dan `ParseOutcome`. Dengan `--fixture <nama>`, alat ini menulis `Tests/ReceiptKitTests/Fixtures/<nama>.txt` dan `<nama>.json` yang diisi dari hasil parse, dengan field yang kosong ditulis `null`. JSON itu wajib dicek dan dikoreksi dengan mata sebelum di-commit, karena isinya tebakan parser.
- [ ] **Step 7:** Verifikasi manual: jalankan `receipt-ocr` pada satu foto struk dan satu screenshot. Pastikan label dan angka total ada di baris yang sama. Commit `feat(receiptkit): line assembly and receipt-ocr tool`.

---

### Task 8: Uji akurasi dengan data asli

**Files:**
- Create: `ReceiptKit/Tests/ReceiptKitTests/AccuracyTests.swift`, `ReceiptKit/Tests/ReceiptKitTests/Fixtures/README.md`, `Fixtures/baseline.json`, 3 fixture awal (`indomaret-01`, `gopay-01`, `dana-01`, masing-masing `.txt` dan `.json`)

**Interfaces:**
- Format fixture `<nama>.json`: `{"kind": "camera"|"screenshot", "merchant": "…", "date": "yyyy-MM-dd", "total": 7500}`. Kalau field berisi `null`, artinya yang diharapkan memang kosong. `<nama>.txt` berisi baris hasil OCR, satu per baris.
- `baseline.json`: `{"total": 0.0, "date": 0.0, "merchant": 0.0, "maxConfidentWrong": 0}`. Tiga angka pertama adalah akurasi minimum (0–1). `maxConfidentWrong` adalah batas jumlah fixture yang hasilnya `.confident` tapi ada field yang salah.

- [x] **Step 1:** Tulis `AccuracyTests.testFixtureAccuracy`. Test membaca semua pasangan fixture, menjalankan `ReceiptParser.parse` dengan `today` = 2026-12-31, lalu menghitung akurasi per field. Field dihitung benar kalau sama dengan JSON; `.needsReview` dengan nilai benar tetap dihitung benar. Test mencetak tabel `field | benar/jumlah | %`, lalu `XCTAssertGreaterThanOrEqual(akurasi, baseline[field])` per field. Merchant dibandingkan memakai `Categorizer.key`. Test juga mencetak baris `yakin tapi salah | jumlah | nama fixture` dan memeriksa `jumlah <= baseline.maxConfidentWrong` (Review Focus 8). Angka ini yang paling penting, karena hasil yakin langsung tersimpan tanpa dicek pengguna.
- [x] **Step 2:** Tulis 3 fixture awal dari contoh di Task 4 dan Task 5. Isi baseline dengan akurasi yang tercetak dan `maxConfidentWrong` 0.
- [x] **Step 3:** `swift test --package-path ReceiptKit --filter AccuracyTests`. Expected: PASS, tabel tercetak.
- [x] **Step 4:** Tulis `Fixtures/README.md`: cara menambah fixture lewat perintah `receipt-ocr` dari Task 7, atau tombol ekspor OCR di build DEBUG (Task 12), aturan menghapus nama dan nomor rekening pribadi sebelum commit, dan cara menaikkan baseline setelah akurasi membaik.
- [x] **Step 5:** Commit `test(receiptkit): fixture accuracy harness`.
- [ ] **Step 6: Berhenti untuk review.** Kumpulkan 10–20 struk dan screenshot asli, ubah jadi fixture dengan `receipt-ocr --fixture`, koreksi JSON-nya, lalu jalankan `AccuracyTests`. Perbaiki aturan dulu kalau ada hasil yakin tapi salah, sebelum lanjut ke Task 9.

---

### Task 9: Lapisan data aplikasi

**Files:**
- Create: `Struffy/Models/Transaction.swift`, `Struffy/Models/MerchantCategory.swift`, `Struffy/Services/PhotoStore.swift`, `Struffy/Services/SharedStore.swift`, `Struffy/Formatting/Rupiah.swift`, `Struffy/Struffy.entitlements`
- Modify: `project.yml` (dependensi `ReceiptOCR`, App Group `group.com.fadhil.struffy` di target `Struffy`)
- Test: `StruffyTests/SummaryTests.swift`

**Interfaces:**
- Produces:

```swift
@Model final class Transaction {
    var id: UUID; var merchant: String; var date: Date; var total: Int; var adminFee: Int?
    var category: String; var source: String; var photoFilename: String?; var createdAt: Date
    var ocrLines: [String]                 // baris OCR asli, untuk ekspor fixture
    var spent: Int { total + (adminFee ?? 0) }
}
@Model final class MerchantCategory { @Attribute(.unique) var merchantKey: String; var category: String }

enum PhotoStore { static func save(_ image: CGImage) throws -> String; static func url(for filename: String) -> URL }
enum SharedStore { static let appGroup = "group.com.fadhil.struffy"; static func container(inMemory: Bool = false) throws -> ModelContainer }
enum Rupiah { static func format(_ value: Int) -> String }   // "Rp54.500"
func monthlySummary(_ txs: [Transaction], month: DateComponents, calendar: Calendar = .jakarta) -> [(category: String, amount: Int)]
```

- [x] **Step 1: Tulis test yang gagal** di `SummaryTests`:
  - `Rupiah.format(54500) == "Rp54.500"`.
  - `monthlySummary` atas 3 transaksi Desember (2 Makan & Minum 20.000 + 25.000 dengan adminFee 1.000, 1 Transportasi 50.000) dan 1 transaksi November mengembalikan `[("Transportasi", 50000), ("Makan & Minum", 46000)]`, urut nominal menurun.
- [x] **Step 2:** `xcodegen generate && xcodebuild test -scheme Struffy -destination …`. Expected: FAIL.
- [x] **Step 3:** Implementasikan sesuai Interfaces.
  - OCR memakai `VisionTextRecognizer` dari `ReceiptOCR` (Task 7), tidak ditulis ulang di aplikasi.
  - `PhotoStore` menyimpan JPEG 0.7 di container App Group, folder `Receipts/`.
  - `SharedStore.container` memakai URL store di App Group. Mode `inMemory` dipakai untuk test.
  - App Group dipasang di sini, bukan di Task 13, karena `PhotoStore` dan `SharedStore` sudah memakainya. Kalau `containerURL(forSecurityApplicationGroupIdentifier:)` mengembalikan `nil` (misalnya entitlement belum aktif di akun pengembang yang dipakai), keduanya memakai folder Application Support milik aplikasi dan mencatat peringatan, supaya aplikasi tetap jalan. Share Extension di Task 13 tetap butuh App Group yang aktif.
- [x] **Step 4:** Jalankan test. Expected: PASS.
- [x] **Step 5:** Commit `feat(app): models, OCR, storage`.

---

### Task 10: Alur simpan otomatis

**Files:**
- Create: `Struffy/Features/Capture/CaptureCoordinator.swift`
- Test: `StruffyTests/CaptureCoordinatorTests.swift`

**Interfaces:**
- Consumes: `ReceiptParser`, `Categorizer`, `DuplicateCheck`, `TextRecognizing` (Task 7), `PhotoStore`, model dari Task 9.
- Produces:

```swift
enum CaptureResult {
    case saved(Transaction)
    case review(ReceiptFields, [ReviewReason], photoFilename: String, category: String, ocrLines: [String])
    case duplicate(ReceiptFields, photoFilename: String, category: String, ocrLines: [String])
    case rejected(RejectReason)
}
@MainActor final class CaptureCoordinator {
    init(context: ModelContext, recognizer: TextRecognizing, today: @escaping () -> Date = Date.init)
    func process(_ image: CGImage, kind: InputKind) async throws -> CaptureResult
    func save(_ fields: ReceiptFields, category: String, photoFilename: String?, ocrLines: [String]) throws -> Transaction  // dipanggil dari layar Cek hasil
}
```

- [x] **Step 1: Tulis test yang gagal** dengan `FakeRecognizer` (mengembalikan baris tetap) dan container in-memory:
  - Struk yakin menghasilkan `.saved`, 1 transaksi tersimpan dengan kategori dari `Categorizer`.
  - Total ambigu menghasilkan `.review` dan 0 transaksi tersimpan.
  - Struk yang sama diproses dua kali: pertama `.saved`, kedua `.duplicate`, dan tetap 1 transaksi.
  - Screenshot top-up menghasilkan `.rejected(.incomingMoney)`. Foto tidak disimpan.
  - `save` dengan `total == nil` melempar error dan tidak menyimpan apa pun (constraint global).
- [x] **Step 2:** Jalankan `xcodebuild test`. Expected: FAIL.
- [x] **Step 3: Implementasi.** OCR, lalu parse. Kalau ditolak, langsung kembalikan tanpa menyimpan foto. Kalau tidak, simpan foto, ambil memori kategori dari `MerchantCategory`, cek duplikat terhadap transaksi di tanggal yang sama, lalu simpan hanya kalau `.confident` dan bukan duplikat.
- [x] **Step 4:** Jalankan test. Expected: PASS.
- [x] **Step 5:** Commit `feat(app): capture coordinator`.

---

### Task 11: Layar foto, pilih screenshot, notifikasi, dan Cek hasil

**Files:**
- Create: `Struffy/Features/Capture/DocumentScannerView.swift`, `Struffy/Features/Capture/ReviewView.swift`, `Struffy/Features/Capture/SavedToast.swift`
- Modify: `Struffy/App/StruffyApp.swift`

**Interfaces:**
- Consumes: `CaptureCoordinator`, `CaptureResult`.

- [x] **Step 1:** `DocumentScannerView` membungkus `VNDocumentCameraViewController` dan mengembalikan halaman pertama sebagai `CGImage`. Di simulator (`VNDocumentCameraViewController.isSupported == false`), tombol kamera disembunyikan dan PhotosPicker tetap ada.
- [x] **Step 2:** `ReviewView` menampilkan foto di atas dan isian di bawah: toko, tanggal (`DatePicker`), total, biaya admin bila ada, dan kategori (`Picker` dari `Categorizer.all`). Isian dengan alasan ragu diberi tanda dan keterangan:
  - `totalMissing`: "Total tidak terbaca"
  - `totalAmbiguous`: "Ada beberapa total: Rp20.000, Rp22.000"
  - `dateMissing`: "Tanggal tidak terbaca"
  - `dateInFuture`: "Tanggal di masa depan"
  - `unknownScreenshotSource`: "Aplikasi pembayaran tidak dikenali"

  Tombol **Simpan** menolak total kosong dengan pesan "Isi total dulu". Kategori yang diubah pengguna disimpan ke `MerchantCategory`.
- [x] **Step 3:** `SavedToast` menampilkan "Tersimpan: {toko} {Rp}" dengan tombol **Ubah** yang membuka Detail. Toast hilang setelah 4 detik.
- [x] **Step 4:** Penanganan hasil lain:
  - `.duplicate`: dialog "Transaksi yang sama sudah ada. Tetap simpan?" dengan pilihan **Simpan** atau **Batal**.
  - `.rejected`: pesan "Ini uang masuk atau top-up, jadi tidak dicatat sebagai pengeluaran."
  - Gagal OCR: pesan "Teks tidak terbaca. Coba foto ulang dengan cahaya lebih terang."
- [ ] **Step 5:** Verifikasi manual di simulator: pilih screenshot GoPay dari Photos (seret gambar ke simulator), lalu pastikan toast muncul. Verifikasi di iPhone asli untuk kamera. Catat hasilnya di deskripsi commit.
- [x] **Step 6:** Commit `feat(app): capture and review screens`.

---

### Task 12: Beranda, Detail, dan Rekap

**Files:**
- Create: `Struffy/Features/Home/HomeView.swift`, `Struffy/Features/Detail/DetailView.swift`, `Struffy/Features/Summary/SummaryView.swift`

**Interfaces:**
- Consumes: `Transaction`, `monthlySummary`, `Rupiah.format`, `CaptureCoordinator`.

- [x] **Step 1:** `HomeView` menampilkan total bulan berjalan (jumlah `spent`), daftar transaksi terbaru dikelompokkan per tanggal, tombol utama **Foto struk**, tombol **Pilih screenshot** (PhotosPicker), dan tautan ke Rekap. Kalau kosong, tampilkan "Belum ada catatan. Foto struk pertamamu."
- [x] **Step 2:** `DetailView` menampilkan foto asli (ketuk untuk perbesar) dan isian yang bisa diubah dengan aturan simpan yang sama seperti `ReviewView`, plus tombol **Hapus** dengan konfirmasi.
  - Mengubah kategori memperbarui `MerchantCategory`.
  - Di build `DEBUG`, ada tombol **Ekspor teks OCR** yang membagikan `.txt` berisi baris OCR asli untuk dijadikan fixture (Task 8). Isinya diambil dari `Transaction.ocrLines`.
- [x] **Step 3:** `SummaryView` punya pemilih bulan, total bulan itu, dan daftar per kategori memakai `monthlySummary` beserta batang persentase sederhana.
- [ ] **Step 4:** Verifikasi manual alur penuh: foto, simpan, ubah, rekap, lalu hapus. Commit `feat(app): home, detail, summary`.

---

### Task 13: Share Extension

**Files:**
- Create: `StruffyShare/ShareViewController.swift`, `StruffyShare/Info.plist`, `StruffyShare/StruffyShare.entitlements`
- Modify: `project.yml` (target `StruffyShare` dengan App Group `group.com.fadhil.struffy` yang sama seperti `Struffy` di Task 9)

**Interfaces:**
- Consumes: `SharedStore`, `CaptureCoordinator`, `VisionTextRecognizer`.

- [x] **Step 1:** Extension menerima `public.image` dan maksimal 1 gambar (`NSExtensionActivationSupportsImageWithMaxCount = 1`).
- [x] **Step 2:** `ShareViewController` memuat gambar, mengecilkannya sampai sisi terpanjang maksimal 2048 piksel, lalu menjalankan `CaptureCoordinator.process(image, kind: .screenshot)` dengan `SharedStore.container()`. Gambar dikecilkan karena Share Extension punya batas memori yang jauh lebih kecil dari aplikasi, dan OCR `.accurate` pada screenshot penuh bisa melewatinya.
  - `.saved`: tampilkan "Tersimpan: {toko} {Rp}", lalu tutup.
  - `.rejected`: tampilkan pesan yang sama seperti Task 11.
  - `.review` atau `.duplicate`: jangan buat `Transaction`. Simpan file draf `pending/<uuid>.json` di App Group, berisi `ReceiptFields`, alasan, nama foto, dan kategori. Tampilkan "Perlu dicek. Buka Struffy untuk menyelesaikan."
- [x] **Step 3:** Aplikasi utama memeriksa folder `pending/` saat aktif dan membuka `ReviewView` untuk draf pertama. Draf dihapus setelah disimpan atau dibatalkan.
- [ ] **Step 4:** Verifikasi manual di iPhone: screenshot GoPay, Bagikan, pilih Struffy. Transaksi harus muncul di Beranda. Commit `feat(share): share extension`.

---

### Task 14: README, data uji, dan TestFlight

**Files:**
- Create: `README.md`, `docs/testflight-checklist.md`

- [x] **Step 1:** Isi `README.md`:
  - Masalah yang diselesaikan, dalam satu paragraf.
  - GIF demo.
  - Alasan semua diproses di perangkat (privasi, tanpa biaya server).
  - Cara menangani hasil ragu.
  - Arsitektur, yaitu `ReceiptKit` dan aplikasi.
  - Tabel akurasi dari `AccuracyTests` beserta jumlah fixture.
  - Cara menjalankan test.
- [x] **Step 2:** Isi `docs/testflight-checklist.md`:
  - Akun Apple Developer berbayar.
  - Ikon aplikasi.
  - Deskripsi privasi: "Data tidak dikumpulkan".
  - Daftar penguji.
  - Formulir masukan, berupa tautan Google Form yang diisi pemilik.
- [x] **Step 3:** Pastikan ketiga syarat portofolio di spesifikasi punya tempat yang jelas untuk diisi:
  - jumlah fixture dan akurasi di README
  - jumlah penguji
  - catatan masukan di `docs/feedback.md`
- [x] **Step 4:** Jalankan semua test (`swift test --package-path ReceiptKit` dan `xcodebuild test`). Expected: PASS. Commit `docs: readme and release checklist`.

---

## Urutan lanjutan (disepakati 23 Desember 2026)

Dasarnya ulasan pengguna aplikasi sejenis di App Store. Keluhan yang belum dijawab Struffy adalah data hilang saat ganti HP. Widget (Task 18) masuk versi 2. Deteksi screenshot baru ditunda karena butuh izin akses Foto.

### Task 15: Cadangan data dan ekspor CSV

**Files:**
- Create: `Struffy/Features/Data/Backup.swift`, `Struffy/Features/Data/CSVExport.swift`, `Struffy/Features/Data/DataView.swift`, `StruffyTests/BackupTests.swift`

- [x] **Step 1:** Satu file `.struffy` berisi semua transaksi, koreksi kategori, dan foto. Dibuat dengan AppleArchive, jadi foto dibaca satu per satu dan tidak perlu dependensi ZIP.
- [x] **Step 2:** Pemulihan hanya menambah. Catatan yang sudah ada tidak diubah, file rusak ditolak utuh, dan kegagalan di tengah jalan tidak meninggalkan foto.
- [x] **Step 3:** Ekspor CSV dengan pemisah titik koma, supaya langsung terbagi kolomnya di Excel berbahasa Indonesia.
- [x] **Step 4:** Layar **Data kamu**, dibuka dari Rekap dan dari Beranda yang masih kosong.
- [ ] **Step 5:** Verifikasi manual di iPhone: buat cadangan, simpan ke Files, lalu pulihkan.

### Task 16: Uji format bayar dengan screenshot asli

Menunggu screenshot dari pemilik, dengan nama orang dan nomor rekening yang sudah ditutup.

- [ ] **Step 1:** Jadikan fixture untuk GoPay, DANA, OVO, ShopeePay, m-banking, dan struk SPBU. Ukur dulu sebelum mengubah aturan.
  - Sudah: DANA (5), GoPay (1), SeaBank (1), diterima 23 Desember 2026. Belum: OVO, ShopeePay, m-banking lain, SPBU.
- [ ] **Step 2:** Perbaiki aturan, lalu perbarui tabel akurasi di README. Format yang belum diuji tidak disebut di App Store.

### Task 17: Back Tap dan Shortcut

Dikerjakan setelah Task 16, karena hasilnya bergantung pada pembacaan screenshot.

- [x] **Step 1:** App Intent yang menerima gambar dari Shortcut, memakai ulang alur Share Extension. Hasilnya masuk antrean Cek hasil, tidak langsung tercatat.
- [x] **Step 2:** Panduan memasang Back Tap di dalam aplikasi.
- [x] **Step 3:** Verifikasi manual di iPhone (dikonfirmasi pemilik 23 Desember 2026). Back Tap tidak ada di simulator.

### Task 18 (versi 2): Widget layar utama

**Files:**
- Create: `Struffy/Models/WidgetContent.swift`, `StruffyWidget/StruffyWidget.swift`, `StruffyWidget/MonthWidgetView.swift`, `StruffyTests/WidgetTests.swift`

- [x] **Step 1:** `WidgetContent` menghitung lewat `MonthReport`. Test: total sama dengan Beranda, bulan baru mulai dari nol, database rusak menjadi error, draf hanya dihitung.
- [x] **Step 2:** Ukuran kecil (total dan kode batang) dan sedang (ditambah dua transaksi terakhir dan tombol Foto struk).
- [x] **Step 3:** Pilihan Sembunyikan nominal di Edit Widget.
- [x] **Step 4:** Tombol Foto struk membuka kamera setelah pembukaan selesai dan draf yang tertunda dicek.
- [ ] **Step 5:** Verifikasi manual di iPhone: pasang widget, buka kamera dari tombolnya, simpan struk, lalu lihat totalnya berubah.
