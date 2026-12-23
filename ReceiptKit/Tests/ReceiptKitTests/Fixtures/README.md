# Fixture uji akurasi

Setiap fixture terdiri dari dua file dengan nama yang sama:

- `<nama>.txt`: baris hasil OCR, satu per baris.
- `<nama>.json`: hasil yang benar, `{"kind": "camera"|"screenshot", "merchant": "…", "date": "yyyy-MM-dd", "total": 7500}`. Isi `null` kalau field itu memang tidak ada. Untuk layar uang masuk yang harus ditolak, ketiga field diisi `null`.

`total` di screenshot adalah total bayar dikurangi biaya admin.

## Menambah fixture

1. Dari folder repo, jalankan `swift run --package-path ReceiptKit receipt-ocr <file> --kind camera --fixture <nama>`. Pakai `--kind screenshot` untuk screenshot. Untuk struk kertas, pakai **Pindai Dokumen** di app Files supaya hasilnya terpotong dan lurus.
   Untuk `camera`, alat ini memotong dan meluruskan foto dulu supaya mirip hasil pemindai di aplikasi. Pakai `--save-image <png>` untuk melihat gambar yang dibaca OCR.
   Di build Debug, buka detail transaksi lalu tekan lama foto struknya. Menu **Ekspor teks OCR** membagikan file `.txt`.
2. Bandingkan JSON dengan foto aslinya, lalu koreksi. Isi awalnya cuma tebakan parser.
3. Hapus data pribadi dari `.txt` dan `.json` **sebelum commit**: nama orang, nomor rekening, nomor telepon, dan nomor kartu. Ganti dengan data palsu yang bentuknya sama, supaya tata letaknya tetap teruji.
4. Jalankan `swift test --package-path ReceiptKit --filter AccuracyTests`.

Jangan commit foto aslinya.

## Baseline

`baseline.json` berisi akurasi minimum per field (0–1) dan `maxConfidentWrong`, yaitu batas jumlah hasil yang dianggap yakin tapi salah. `maxConfidentWrongTotalOrDate` menghitung bagian yang total atau tanggalnya salah, dan harus tetap 0. Test gagal kalau akurasi turun atau jumlah itu naik.

Setelah aturan diperbaiki dan akurasi membaik, salin angka dari tabel yang dicetak test ke `baseline.json`. Akurasi bisa turun waktu fixture baru yang lebih sulit ditambahkan. Dalam kasus itu baseline boleh diturunkan, dengan alasannya di pesan commit. Hasil yakin langsung tersimpan tanpa dicek pengguna, jadi `maxConfidentWrong` sebaiknya terus diturunkan. Isinya sekarang hanya nama toko yang salah, kebanyakan karena namanya berupa logo.
