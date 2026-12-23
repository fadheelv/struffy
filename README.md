# Struffy

Foto struk kertas atau bagikan screenshot bukti bayar, dan Struffy mencatatnya sebagai pengeluaran. Semua dibaca di iPhone, tanpa server.

![Demo: cek hasil yang ragu, simpan, lalu lihat rekap bulanan](docs/media/demo.gif)

## Masalahnya

Mencatat pengeluaran itu membosankan, jadi kebanyakan orang berhenti setelah seminggu. Padahal buktinya sudah ada: struk kertas di dompet dan screenshot "Pembayaran berhasil" di galeri. Struffy membaca keduanya dan mengisi toko, tanggal, total, serta kategorinya. Pengguna tinggal mengecek dan menekan Simpan. Yang ragu ditandai, dan angka tebakan tidak pernah disimpan diam-diam.

## Kenapa semua diproses di perangkat

- **Privasi.** Struk dan bukti transfer berisi nama, nomor rekening, dan kebiasaan belanja. Teksnya dibaca dengan Vision di iPhone, dan foto serta database tidak pernah keluar dari perangkat. Aplikasi ini tidak membuat satu pun permintaan jaringan.
- **Tanpa biaya server.** Tidak ada API OCR berbayar, tidak ada backend yang harus dijaga, dan aplikasi tetap jalan tanpa sinyal.
- **Bagian sulitnya bukan OCR.** Vision membaca teks cetak dengan baik. Yang sulit adalah memahami teksnya, misalnya mana total dan mana subtotal, dan itu dikerjakan oleh aturan yang bisa diuji (lihat Arsitektur).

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
| Uang masuk atau top-up dompet digital | Ditolak dengan penjelasan, karena itu bukan pengeluaran |

Transaksi tanpa total tidak pernah tersimpan. Aturan ini dijaga di satu tempat (`CaptureCoordinator.save`) yang dipakai aplikasi maupun Share Extension.

## Arsitektur

```
ReceiptKit/                 Paket Swift, bisa diuji di Mac dengan `swift test`
  ReceiptKit                Teks OCR → transaksi atau alasan ragu. Tanpa UIKit, tanpa Vision
  ReceiptOCR                Vision: gambar → baris teks, termasuk meluruskan baris yang miring
  receipt-ocr               Alat Mac untuk mengubah foto menjadi fixture uji
Struffy/                    Aplikasi SwiftUI + SwiftData, hanya membungkus paket di atas
StruffyShare/               Share Extension untuk screenshot dari aplikasi lain
```

Pemisahan ini membuat bagian yang paling sering salah, yaitu memahami teks, bisa diuji ratusan kali per detik tanpa kamera atau simulator. Contoh aturannya:

- Blok teks yang sebaris digabung dulu, karena Vision sering memisah `TOTAL` dan `7.500` menjadi dua blok.
- `54.500,00` dan `Rp54,500.00` sama-sama dibaca 54500.
- "Total Item 3" dan "Subtotal" tidak dianggap total.
- Huruf Kiril yang mirip huruf Latin (Vision kadang membaca "Kopi" sebagai "Кopi") diubah dulu.

Share Extension punya batas memori yang jauh lebih kecil, jadi gambar dikecilkan ke 2048 piksel dulu. Hasil yang ragu tidak disimpan oleh extension. Hasilnya ditaruh sebagai draf di App Group, lalu dibuka di layar Cek hasil saat aplikasi aktif.

## Desain

Aplikasinya dibayangkan sebagai mesin struk di meja kasir, karena struk adalah benda yang sudah dikenal semua penggunanya.

- **Satu bulan, satu struk.** Beranda mencetak pengeluaran di kertas yang keluar dari celah mesin. Bulan lama jadi sobekan sendiri di bawahnya.
- **Kode batang belanja.** Setiap batang adalah satu transaksi: lebarnya nominal, warnanya kategori. Bentuknya berbeda setiap bulan, dan tetap data yang benar, bukan hiasan.
- **Kode batangnya bisa dipindai.** Tahan dan geser jari: sinar merah menyorot satu transaksi, lalu nama toko dan nominalnya muncul di angka besar. Posisi batang dihitung di `BarcodeLayout` yang punya unit test, dan dipakai untuk menggambar sekaligus mencari batang di bawah jari. Gesture-nya memakai `UILongPressGestureRecognizer`, karena versi SwiftUI menahan guliran layar di iOS 17.
- **Maskotnya adalah lampu status.** Struffy, struk kecil di badan mesin, melirik ke kanan dan kiri selama gambar dibaca, melompat setelah tersimpan, dan mengikuti jari saat kode batang dipindai. Digambar dengan `Shape`, jadi tajam di semua ukuran tanpa file gambar.
- **Icon kategori digambar sendiri.** Bentuknya potongan struk sobek seperti maskot, digambar dengan `Shape` (`StruffyIcon`). Semuanya satu warna penuh, karena bagian transparan sulit dilihat di ukuran kecil. Tagihan memakai "Rp", bukan petir, karena isinya juga air, internet, dan BPJS. Tombol umum seperti kembali dan hapus tetap memakai SF Symbols.
- **Pembukaan tanpa layar kosong.** Layar pembuka sistem sudah berisi maskot, dan bingkai pertama `OpeningView` sama persis dengannya. Mesinnya lalu naik jadi bagian atas Beranda dan struknya tercetak. Tidak ada indikator loading, karena data lokal memang tidak perlu ditunggu. Dengan Reduce Motion, semuanya diganti pudar singkat.
- **Banyak struk sekaligus.** Tiap foto dari pemindai dianggap satu struk. Semuanya dibaca dulu tanpa menyela, dicek satu per satu, lalu ada ringkasan seperti "3 dari 4 struk", jadi tidak ada foto yang hilang diam-diam.
- **Rekap menjawab dulu, baru menunjukkan grafik.** Maskot membandingkan belanja dengan bulan sebelumnya sampai tanggal yang sama, supaya awal bulan tidak selalu terlihat hemat. Kalau bulan sebelumnya belum tercatat penuh, perbandingannya tidak ditampilkan.
- **Kategori di Rekap bisa dibuka.** Transaksinya muncul di bawah kategorinya, terbesar dulu, dan dari sana bisa langsung ke detail. Tidak pindah halaman, supaya kategori lain tetap mudah dibandingkan.
- **Simpan terasa selesai.** Struk baru keluar baris demi baris, lalu dicap "Tersimpan" dengan getaran.
- **Kertas kuning dan stabilo untuk hasil ragu.** Seperti salinan nota, hasil yang belum tercatat tampil di kertas kuning, dan hanya isian yang ragu yang distabilo. Kertasnya jadi putih setelah disimpan.
- **Biru di atas, kertas putih di tengah.** Latar biru bergradasi ke hampir putih, supaya struk dan tombol jadi yang paling jelas. Kuning hanya dipakai untuk hal yang perlu dicek, jadi artinya tidak pernah rancu. Semua warna ada di `Theme.swift`.
- **Tanpa aset atau font tambahan.** Gerigi kertas, kode batang, dan celah mesin digambar dengan `Shape` dan `Canvas`. Teksnya SF Rounded, sekarakter dengan maskot, dan angka totalnya SF Pro versi rapat, seperti cetakan kasir. Keduanya bawaan iOS, jadi tetap mengikuti ukuran teks pilihan pengguna.
- **Aksesibel.** Warna kategori selalu ditemani ikon atau nama, karena biru dan ungu mirip bagi sebagian orang buta warna. Teks mengikuti Dynamic Type, dan animasi cetak dilewati kalau Reduce Motion aktif.

Untuk melihatnya dengan data contoh yang tidak menyentuh database, jalankan build Debug dengan argumen `-contoh` (tambah `-ragu`, `-kosong`, atau `-tersimpan` untuk keadaan lain).

## Akurasi

Diukur oleh `AccuracyTests` terhadap fixture di [`ReceiptKit/Tests/ReceiptKitTests/Fixtures`](ReceiptKit/Tests/ReceiptKitTests/Fixtures). Setiap fixture adalah teks OCR dari struk atau screenshot asli yang data pribadinya sudah diganti data palsu.

<!-- Perbarui tabel ini dari keluaran `swift test --package-path ReceiptKit --filter AccuracyTests`. -->

**Jumlah fixture: 18** (15 struk asli, 3 sintetis). Target portofolio: 150.

| Field | Benar | Akurasi |
| --- | --- | --- |
| Total | 16/18 | 88,9% |
| Tanggal | 18/18 | 100% |
| Toko | 11/18 | 61,1% |
| Yakin tapi salah | 5 | semuanya hanya nama toko |
| Yakin tapi total atau tanggal salah | 0 | |

Catatan jujur:

- Aturannya disetel memakai struk yang sama, jadi angka ini optimistis. Angka yang lebih berarti baru muncul setelah fixture baru ditambahkan tanpa mengubah aturan dulu.
- Nama toko paling sering salah karena di banyak struk namanya berupa logo, bukan teks.
- Screenshot bukti bayar asli belum masuk kumpulan uji. Fixture screenshot yang ada masih sintetis.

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

Kamera dan Share Extension paling baik dicoba di iPhone asli. Di simulator, tombol Foto struk disembunyikan karena pemindai dokumen tidak bisa mengambil gambar di sana.

Cara menambah fixture dari foto sendiri ada di [README fixture](ReceiptKit/Tests/ReceiptKitTests/Fixtures/README.md).

## Status portofolio

- [ ] Kumpulan uji minimal 150 struk dan screenshot asli (sekarang 18, lihat Akurasi)
- [ ] TestFlight dipakai minimal 10 orang di luar pengembang (sekarang 0 penguji, lihat [checklist TestFlight](docs/testflight-checklist.md))
- [ ] Catatan masukan penguji di [docs/feedback.md](docs/feedback.md)
- [x] README yang menjelaskan alasan diproses di perangkat dan cara menangani hasil ragu
