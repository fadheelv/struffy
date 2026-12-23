# Desain aplikasi foto struk (iPhone)

Nama aplikasi: Struffy · Tanggal: 2026-12-22 · Pemilik: Fadhil
Versi ini adalah salinan yang disetujui, lalu direvisi 22 Des 2026 untuk aturan toko, sumber, total screenshot, dan penggabungan baris OCR

## Tujuan dan batasan

Orang bisa mencatat pengeluaran hanya dengan memfoto struk kertas atau memasukkan screenshot bukti bayar digital, tanpa mengetik.

- **Pengguna:** siapa saja yang ingin mencatat keuangan pribadi dan punya iPhone.
- **Berhasil kalau:** struk dan screenshot yang jelas tersimpan benar tanpa diedit. Ini diukur lewat akurasi pada kumpulan uji.
- **Di luar versi 1:** pemasukan dan saldo, baca per item, akun, sinkronisasi, Android.
- **Harus dihindari:** menyimpan angka tebakan tanpa memberi tahu pengguna.

## Pendekatan yang dipertimbangkan

Dipilih **A**. Konsekuensinya, versi 1 belum menjangkau pengguna Android. Input screenshot bukti bayar ditambahkan karena banyak pembayaran sekarang lewat QRIS dan e-wallet, yang tidak menghasilkan struk kertas.

| Pendekatan | Kelebihan | Kekurangan |
| --- | --- | --- |
| **A. iPhone, diproses di perangkat** | Privat, tanpa biaya server, paling cepat jadi | Hanya iPhone |
| B. Flutter, diproses di perangkat | Android dan iPhone | Logika baca struk ditulis sendiri |
| C. Lintas platform dengan server AI | Akurat untuk struk beragam | Biaya per foto, perlu akun |

## Alur dan layar

Setiap struk yang dibaca di aplikasi dicek pengguna sebelum disimpan (diubah 23 Desember 2026 atas permintaan pemilik; sebelumnya hasil yang jelas langsung tersimpan). Share Extension tetap langsung menyimpan hasil yang jelas. Aksi Shortcut "Catat Screenshot" (untuk Ketuk Bagian Belakang) selalu menaruh hasilnya di antrean Cek hasil, dan membuang layar tanpa nominal.

1. Pengguna menekan **Foto struk**, memilih screenshot dari galeri, atau membagikan screenshot dari aplikasi pembayaran.
2. Untuk foto, kamera memotong dan meluruskan struk secara otomatis. Screenshot langsung dibaca.
3. Aplikasi membaca nama toko, tanggal, dan total.
4. Layar **Cek hasil** terbuka dengan foto dan isian yang sudah terisi. Isian yang ragu ditandai.
5. Setelah **Simpan**, muncul notifikasi singkat dengan tombol **Ubah**.

| Layar | Isi |
| --- | --- |
| Beranda | Total bulan ini, daftar transaksi, tombol Foto struk |
| Cek hasil | Foto, toko, tanggal, total, kategori, tombol Simpan |
| Detail | Ubah atau hapus transaksi, lihat foto asli |
| Rekap | Total per kategori per bulan |
| Ketuk dua kali | Panduan memasang aksi Shortcut ke Ketuk Bagian Belakang (ditambahkan 23 Desember 2026) |
| Data kamu | Cadangan, pemulihan, dan ekspor CSV (ditambahkan 23 Desember 2026) |

## Aturan baca struk dan data

Hasil dianggap yakin hanya kalau total dan tanggal sama-sama lolos aturan berikut.

- **Total:** angka di baris berlabel "Total" atau "Grand Total", bukan "Subtotal", "Tunai", atau "Kembali". Hanya boleh ada satu kandidat.
- **Format rupiah:** "54.500", "54,500", dan "Rp 54.500" dibaca 54500.
- **Tanggal:** format hari-bulan-tahun, tidak boleh di masa depan.
- **Toko:** baris teks teratas yang bukan tanggal dan bukan baris total. Kalau kosong, diisi "Tanpa nama".
- **Kategori:** ditentukan dari kata kunci nama toko, selain itu "Lainnya". Koreksi pengguna diingat untuk toko yang sama.
- **Duplikat:** kalau toko, tanggal, dan total sama dengan transaksi yang sudah ada, muncul peringatan sebelum disimpan.
- **Top-up:** struk isi saldo dompet digital (misalnya "TOPUP DANA" dari Alfamart) ditolak seperti screenshot top-up. Top-up pulsa tetap dicatat.
- **Gagal baca:** kolom dibiarkan kosong. Transaksi tidak bisa disimpan tanpa total.

Screenshot bukti bayar punya aturan sendiri karena tata letaknya tetap per aplikasi:

- **Sumber:** dikenali dari teks khas, misalnya "GoPay", "DANA", "OVO", "ShopeePay", atau nama bank. Frasa "Sumber dana" tidak dihitung sebagai DANA.
- **Total:** uang yang benar-benar keluar, yaitu "Total bayar" dikurangi biaya admin, sehingga diskon ikut terhitung. "Nominal" dipakai kalau tidak ada total bayar. Biaya admin dicatat terpisah, bukan ditambahkan diam-diam.
- **Toko:** nama merchant atau penerima.
- **Hanya uang keluar:** layar top-up, terima transfer, dan pindah saldo antar akun sendiri ditolak dengan pesan yang jelas.
- **Virtual account dompet digital:** pembayaran ke "GoPay VA" dan sejenisnya bisa berarti isi saldo sendiri atau membayar orang lain, jadi selalu minta dicek.
- **Tidak dikenali:** dibaca dengan aturan struk biasa, lalu dibuka di layar Cek hasil.

## Keputusan teknis dan ukuran portofolio

Semua dibuat dengan alat bawaan Apple. Logika bacanya dipisah agar bisa diuji tanpa kamera.

| Bagian | Pilihan |
| --- | --- |
| UI | SwiftUI, iOS 17 ke atas |
| Kamera dan potong struk | VisionKit document scanner |
| Baca teks | Vision text recognition, bahasa Indonesia dan Inggris. Blok teks yang sebaris digabung dulu sebelum dibaca aturannya |
| Input screenshot | PhotosPicker, Share Extension, dan App Intent untuk Shortcut |
| Penyimpanan | SwiftData, foto disimpan di perangkat |
| Logika baca | Paket Swift terpisah. Inputnya teks, outputnya transaksi atau alasan ragu |
| Uji | Unit test per aturan, plus uji akurasi terhadap kumpulan struk dan screenshot asli |

Proyek dianggap selesai untuk portofolio kalau tiga hal ini ada:

- [ ] Kumpulan uji minimal 150 struk dan screenshot asli, dengan angka akurasi total, tanggal, dan toko di README
- [ ] Rilis TestFlight yang dipakai minimal 10 orang di luar pengembang, plus catatan masukan mereka
- [ ] README yang menjelaskan alasan diproses di perangkat dan cara menangani hasil ragu
