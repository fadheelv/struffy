# Struffy

Dibuat oleh Fadhil Al Fariz: **[fadhilalfariz.com](https://fadhilalfariz.com)**

Foto struk kertas atau bagikan screenshot bukti bayar, dan Struffy mencatatnya sebagai pengeluaran. Semua dibaca di iPhone, tanpa server.

<img src="docs/media/demo.gif" width="300" alt="Demo: pilih total yang benar, isi tanggal, simpan, lalu buka Rekap sampai kalendernya">

| Beranda | Cek hasil | Detail | Rekap |
| --- | --- | --- | --- |
| <img src="docs/media/beranda.png" width="200" alt="Beranda dengan total bulan ini, kode batang per transaksi, dan daftar belanja"> | <img src="docs/media/cek.png" width="200" alt="Cek hasil dengan total dan tanggal yang ragu distabilo"> | <img src="docs/media/detail.png" width="200" alt="Detail transaksi dengan struk digital di bawahnya"> | <img src="docs/media/rekap.png" width="200" alt="Rekap dengan kalender belanja per tanggal"> |

Semua datanya contoh.

## Masalahnya

Mencatat pengeluaran satu per satu gampang terlewat, padahal buktinya biasanya sudah ada: struk kertas di dompet dan screenshot "Pembayaran berhasil" di galeri. Struffy membaca keduanya dan mengisi toko, tanggal, total, serta kategorinya. Pengguna mengecek lalu menekan Simpan. Angka yang ragu ditandai dan tidak pernah disimpan tanpa ditanya.

## Kenapa semua diproses di perangkat

- **Privasi.** Struk dan bukti transfer berisi nama, nomor rekening, dan kebiasaan belanja. Teksnya dibaca dengan Vision di iPhone, dan aplikasi ini tidak membuat permintaan jaringan.
- **Biaya.** Tidak perlu API OCR berbayar atau backend, dan aplikasi tetap jalan tanpa sinyal.
- **OCR bawaan sudah cukup.** Vision membaca teks cetak dengan baik. Yang sulit adalah membedakan total dari subtotal, dan itu dikerjakan aturan yang bisa diuji (lihat Arsitektur).

## Cara menangani hasil ragu

Kesalahan yang paling berbahaya adalah hasil yang **yakin tapi salah**, karena mudah terlewat. Jadi semua hasil di aplikasi lewat layar Cek hasil, dan aturannya condong ke menandai ragu. Share Extension masih menyimpan sendiri kalau hasilnya jelas, supaya pengguna tidak perlu pindah aplikasi:

| Keadaan | Yang dilakukan |
| --- | --- |
| Total, tanggal, dan sumber jelas | Layar Cek hasil dengan semua isian terisi, tinggal pilih kategori dan Simpan. Dari Share Extension langsung disimpan |
| Ada beberapa kandidat total (misalnya Total dan Grand Total berbeda) | Layar Cek hasil, kandidatnya bisa diketuk |
| Total terpotong, tidak terbaca, atau ada angka lebih besar di bawah baris total | Total dikosongkan, pengguna mengisi sendiri |
| Tanggal tidak terbaca atau di masa depan | Pengguna memilih tanggal |
| Screenshot dari aplikasi yang tidak dikenali | Layar Cek hasil |
| Transaksi yang sama sudah ada | Ditanya dulu sebelum disimpan |
| Pembayaran ke virtual account dompet digital (misalnya "GoPay VA") | Layar Cek hasil dengan peringatan, karena bisa jadi isi saldo milik sendiri |
| Uang masuk atau top-up dompet digital | Ditolak dengan penjelasan, karena itu bukan pengeluaran |

Transaksi tanpa total tidak pernah tersimpan. Aturan ini dijaga di satu tempat (`CaptureCoordinator.save`) yang dipakai aplikasi maupun Share Extension.

## Mencatat dengan ketuk dua kali

Aksi Shortcut "Catat Screenshot" bisa dipasang ke Ketuk Bagian Belakang, jadi bukti bayar tercatat tanpa menyimpan screenshot atau berpindah aplikasi. Pemasangannya manual karena iOS tidak mengizinkan aplikasi melakukannya sendiri. Panduannya ada di bagian bawah Rekap.

- **Tidak pernah langsung menyimpan.** Hasil yang jelas pun menunggu di layar Cek hasil, karena ketukannya bisa tersenggol dan pengguna belum melihat hasil bacanya.
- **Layar tanpa nominal dibuang.** Kalau tidak, ketukan yang tidak sengaja menumpuk draf dan foto layar yang tidak ada hubungannya dengan belanja.
- **Memakai alur Share Extension.** `ShareFlow` dipakai keduanya, bedanya hanya `autoSave: false`.

## Widget

Widget kecil menampilkan total bulan ini dan kode batangnya. Ukuran sedang menambah dua transaksi terakhir dan tombol yang langsung membuka kamera.

- **Angkanya sama dengan Beranda.** Widget membaca database yang sama lewat App Group dan menghitungnya dengan `MonthReport`, kode yang juga dipakai Beranda. Database-nya hanya dibaca.
- **Gagal dibaca bukan Rp0.** Kalau database-nya tidak bisa dibuka, widget mengatakannya. Total nol akan terlihat seperti catatan yang hilang.
- **Diperbarui saat perlu.** Aplikasi memuat ulang widget setiap kali ditinggalkan, begitu juga Share Extension dan Shortcut setelah selesai. Satu jadwal tambahan di tengah malam membuat totalnya kembali nol saat bulan berganti.
- **Nominal bisa disembunyikan.** Layar utama sering terlihat orang lain. Pilihannya ada di Edit Widget.

## Cadangan dan ekspor

Tanpa server dan akun, data di iPhone adalah satu-satunya salinan. Jadi semua catatan, koreksi kategori, dan foto bisa disimpan ke satu file `.struffy`, lalu dipulihkan di iPhone lain.

- **Hanya menambah.** Catatan yang sudah ada tidak ditimpa, jadi memulihkan file yang sama dua kali tidak membuat duplikat.
- **Diperiksa utuh dulu.** File yang rusak atau terpotong ditolak sebelum ada yang disimpan. Nama foto di dalamnya juga diperiksa, supaya file dari orang lain tidak bisa menulis ke luar folder foto.
- **Tanpa pustaka ZIP.** Formatnya AppleArchive, bawaan iOS. Kekurangannya, file ini tidak bisa dibuka di Windows. Untuk itu ada ekspor CSV.
- **Tidak dienkripsi.** Kata sandi yang terlupa berarti datanya hilang, padahal cadangan dibuat untuk mencegah itu. Aplikasi memberi tahu bahwa isinya bisa dibaca siapa pun yang punya filenya.

CSV memakai titik koma, karena di Excel berbahasa Indonesia koma adalah tanda desimal. Nama toko yang diawali `=` diberi tanda petik supaya tidak dijalankan sebagai rumus.

## Arsitektur

```
ReceiptKit/                 Paket Swift, bisa diuji di Mac dengan `swift test`
  ReceiptKit                Mengubah teks OCR jadi transaksi atau alasan ragu. Tanpa UIKit dan Vision
  ReceiptOCR                Membaca gambar dengan Vision dan meluruskan baris yang miring
  receipt-ocr               Alat Mac untuk mengubah foto menjadi fixture uji
Struffy/                    Aplikasi SwiftUI + SwiftData, hanya membungkus paket di atas
StruffyShare/               Share Extension untuk screenshot dari aplikasi lain
StruffyWidget/              Widget layar utama, memakai model dan gambar dari aplikasi
```

Bagian yang paling sering salah adalah memahami teks. Karena dipisah, 70 test-nya selesai dalam waktu kurang dari satu detik di Mac, tanpa kamera atau simulator. Contoh aturannya:

- Blok teks yang sebaris digabung dulu, karena Vision sering memisah `TOTAL` dan `7.500` menjadi dua blok.
- `54.500,00` dan `Rp54,500.00` sama-sama dibaca 54500.
- "Total Item 3" dan "Subtotal" tidak dianggap total.
- Huruf Kiril yang mirip huruf Latin (Vision kadang membaca "Kopi" sebagai "Кopi") diubah dulu.

Share Extension punya batas memori yang jauh lebih kecil, jadi gambar dikecilkan ke 2048 piksel dulu. Hasil yang ragu tidak disimpan oleh extension. Hasilnya ditaruh sebagai draf di App Group, lalu dibuka di layar Cek hasil saat aplikasi aktif.

## Desain

Tampilannya meniru mesin struk kasir. Beranda mencetak satu struk per bulan, dan struk bulan lama ada di bawahnya.

- **Kode batang.** Satu batang mewakili satu transaksi: lebarnya nominal, warnanya kategori. Kalau lebih dari 40, batangnya digabung per kategori. Tahan dan geser untuk melihat toko dan nominalnya. `BarcodeLayout` menghitung posisi batang untuk gambar dan sentuhan sekaligus, dan punya unit test. Gesture-nya memakai `UILongPressGestureRecognizer`, karena versi SwiftUI menahan guliran layar di iOS 17.
- **Kertas kuning dan stabilo.** Hasil yang belum tersimpan tampil di kertas kuning, seperti salinan nota. Hanya isian yang ragu yang distabilo.
- **Banyak struk sekaligus.** Tiap foto dari pemindai dianggap satu struk. Semuanya dibaca dulu, dicek satu per satu, lalu dirangkum ("3 dari 4 struk") supaya foto yang gagal tetap ketahuan.
- **Rekap.** Bulan berjalan dibandingkan dengan bulan sebelumnya sampai tanggal yang sama, karena kalau tidak, awal bulan selalu terlihat hemat. Perbandingannya tidak tampil kalau bulan sebelumnya belum tercatat penuh. Kategori dibuka di tempat, tanpa pindah halaman, supaya kategori lain tetap bisa dibandingkan. Belanja per tanggal memakai kalender, bukan grafik batang, karena catatan sebulan biasanya cuma mengisi beberapa tanggal dan dari kalender langsung terlihat belanjanya apa.
- **Detail.** Transaksi tampil sebagai struk untuk dibaca, dengan struk digital di bawahnya. Barang, jumlah, harga, dan pajak hanya dicetak kalau semua harganya, dijumlahkan, cocok dengan total yang tercatat (12 dari 15 fixture struk kertas, lebih jarang di iPhone karena hasil OCR-nya berbeda). Kalau tidak cocok, isinya hanya data yang sudah dicek pengguna. Ketuk struknya untuk membuka foto asli. Isiannya baru terbuka setelah Ubah ditekan. Kategori bisa diganti langsung.
- **Maskot.** Wajahnya menunjukkan keadaan aplikasi: melirik saat membaca gambar dan melompat setelah struk tersimpan.
- **Pembukaan.** Layar pembuka sistem dan bingkai pertama `OpeningView` dibuat sama, jadi perpindahannya tidak terlihat. Tidak ada indikator loading karena datanya lokal.
- **Ikon dan huruf.** Ikon kategori digambar dengan `Shape` dalam satu warna, karena versi dua warnanya sulit dilihat di ukuran kecil. Tagihan memakai "Rp", karena isinya bukan cuma listrik. Teksnya SF Rounded dan angka totalnya SF Pro versi rapat, keduanya bawaan iOS.
- **Aksesibilitas.** Teks mengikuti Dynamic Type, dan animasi disingkat kalau Reduce Motion aktif. Warna kategori selalu ditemani ikon atau nama, karena biru dan ungu mirip bagi sebagian orang buta warna.

Untuk melihatnya dengan data contoh yang tidak menyentuh database, jalankan build Debug dengan argumen `-contoh` (tambah `-ragu`, `-kosong`, atau `-tersimpan` untuk keadaan lain).

## Akurasi

Diukur oleh `AccuracyTests` terhadap fixture di [`ReceiptKit/Tests/ReceiptKitTests/Fixtures`](ReceiptKit/Tests/ReceiptKitTests/Fixtures). Fixture asli adalah teks OCR dari struk sungguhan yang data pribadinya sudah diganti data palsu.

<!-- Perbarui tabel ini dari keluaran `swift test --package-path ReceiptKit --filter AccuracyTests`. -->

**Jumlah fixture: 25** (15 struk dan 7 screenshot asli, 3 sintetis). Target portofolio: 150.

| Field | Benar | Akurasi |
| --- | --- | --- |
| Total | 23/25 | 92,0% |
| Tanggal | 25/25 | 100% |
| Toko | 17/25 | 68,0% |
| Yakin tapi salah | 5 | semuanya hanya nama toko |
| Yakin tapi total atau tanggal salah | 0 | |

Keterbatasan angka ini:

- Aturannya disetel memakai struk yang sama, jadi angka ini optimistis. Angka yang lebih berarti baru muncul setelah fixture baru ditambahkan tanpa mengubah aturan dulu.
- Nama toko paling sering salah karena di banyak struk namanya berupa logo, bukan teks.
- Screenshot asli baru dari tiga aplikasi: DANA (5), GoPay (1), dan SeaBank (1). Sebelum aturannya diperbaiki, total ketujuhnya sudah benar tapi tidak satu pun nama penerimanya terbaca benar. OVO, ShopeePay, dan m-banking lain belum pernah diuji dengan screenshot asli.

Test gagal kalau akurasi turun di bawah `baseline.json` atau jumlah "yakin tapi salah" naik.

## Menjalankan

Diuji dengan Xcode 27.3 (target iOS 17). Butuh juga [XcodeGen](https://github.com/yonaskolb/XcodeGen). File `.xcodeproj` tidak di-commit.

```bash
swift test --package-path ReceiptKit
```

```bash
xcodegen generate
```

```bash
xcodebuild test -scheme Struffy -destination "platform=iOS Simulator,name=iPhone 17"
```

Kamera (termasuk tombol di widget), Share Extension, dan Ketuk Bagian Belakang paling baik dicoba di iPhone asli. Aksi Shortcut-nya sendiri bisa dijalankan dari aplikasi Shortcuts di simulator. Di simulator, tombol Foto struk disembunyikan karena pemindai dokumen tidak bisa mengambil gambar di sana.

Cara menambah fixture dari foto sendiri ada di [README fixture](ReceiptKit/Tests/ReceiptKitTests/Fixtures/README.md).

## Status portofolio

- [ ] Kumpulan uji minimal 150 struk dan screenshot asli (sekarang 22, lihat Akurasi)
- [ ] TestFlight dipakai minimal 10 orang di luar pengembang (sekarang 0 penguji, lihat [checklist TestFlight](docs/testflight-checklist.md))
- [ ] Catatan masukan penguji di [docs/feedback.md](docs/feedback.md)
- [x] README yang menjelaskan alasan diproses di perangkat dan cara menangani hasil ragu
