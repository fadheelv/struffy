# Checklist TestFlight

Centang dari atas ke bawah. Langkah yang butuh akun atau keputusan pemilik ditandai **(pemilik)**.

## Sebelum upload

- [ ] **(pemilik)** Akun Apple Developer Program berbayar aktif (USD 99 per tahun). TestFlight tidak bisa dipakai dengan akun gratis.
- [ ] **(pemilik)** Ganti bundle id kalau perlu. Sekarang `com.fadhil.struffy`, `com.fadhil.struffy.share`, dan App Group `group.com.fadhil.struffy`. Ketiganya harus didaftarkan di Certificates, Identifiers & Profiles dengan nama yang sama.
- [ ] Aktifkan App Group yang sama di kedua App ID (aplikasi dan Share Extension). Tanpa ini, extension menyimpan ke tempat yang tidak dibaca aplikasi.
- [ ] Ikon aplikasi 1024×1024 piksel di `Struffy/Assets.xcassets/AppIcon.appiconset`. Belum ada, jadi App Store Connect akan menolak build.
- [ ] Isi `DEVELOPMENT_TEAM` di `project.yml` dengan Team ID, lalu jalankan `xcodegen generate`.
- [ ] Naikkan `CURRENT_PROJECT_VERSION` setiap upload. Aplikasi dan extension harus punya nomor yang sama.
- [ ] Coba di iPhone asli: foto struk, pilih screenshot, dan bagikan screenshot dari Photos.

## App Store Connect

- [ ] Buat aplikasi baru dengan bundle id di atas.
- [ ] App Privacy: pilih **Data Not Collected** ("Data tidak dikumpulkan"). Ini benar karena tidak ada jaringan, analitik, atau SDK pihak ketiga.
- [x] Export compliance: aplikasi tidak memakai enkripsi selain bawaan iOS. `ITSAppUsesNonExemptEncryption = NO` sudah diisi di `project.yml`, jadi pertanyaan ini tidak muncul di setiap build.
- [ ] Upload lewat Xcode: Product → Archive → Distribute App → TestFlight & App Store.
- [ ] Isi "What to Test" untuk penguji, misalnya: "Foto 3 struk kertas dan bagikan 2 screenshot bukti bayar. Ceritakan kalau ada angka yang salah tersimpan tanpa ditanya."

## Penguji

Target portofolio: minimal 10 orang di luar pengembang.

- [ ] **(pemilik)** Buat grup penguji eksternal. Build pertama untuk penguji eksternal perlu Beta App Review, biasanya sekitar 1 hari.
- [ ] **(pemilik)** Kirim undangan atau link publik.

| # | Nama atau inisial | Diundang | Sudah pasang | Sudah isi masukan |
| --- | --- | --- | --- | --- |
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |
| 5 | | | | |
| 6 | | | | |
| 7 | | | | |
| 8 | | | | |
| 9 | | | | |
| 10 | | | | |

Jumlah penguji aktif: **0**

## Formulir masukan

- [ ] **(pemilik)** Buat Google Form, lalu tempel tautannya di sini: `TODO: tautan Google Form`
- Pertanyaan yang disarankan:
  1. Berapa struk atau screenshot yang kamu coba?
  2. Pernahkah ada angka salah yang tersimpan tanpa ditanya? Kalau ya, struk dari mana?
  3. Seberapa sering kamu harus mengisi sendiri di layar Cek hasil?
  4. Apa yang paling mengganggu?
  5. Mau terus pakai Struffy? (1–5)
- [ ] Rangkum jawabannya di [feedback.md](feedback.md).
