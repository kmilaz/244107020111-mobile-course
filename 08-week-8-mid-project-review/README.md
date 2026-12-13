# Minggu 8 — Mid Project Review & Code Review

### Tujuan

Menilai kesiapan project paruh semester tanpa menambah fitur besar: merapikan riwayat branch dan commit, membuka PR kecil, melakukan review sejawat, dan memastikan tiga pemeriksaan mesin hijau. Bahan review adalah aplikasi Offline Notes hasil Minggu 7, disalin ke folder ini agar mid review berjalan pada aplikasi yang sama.

### Status paruh semester

| Item | Status | Bukti |
| --- | --- | --- |
| Aplikasi berjalan identik dengan akhir Minggu 7 | Lolos | screenshot `screenshots/status-paruh-semester.png` |
| Struktur feature-first | Lolos | `lib/features/{notes,posts,preferences}/{domain,data,presentation}` |
| `domain` steril dari framework | Lolos | 0 hasil pencarian `package:flutter\|dio\|sqflite\|shared_preferences` pada 10 berkas domain |
| `flutter analyze` | Lolos | `No issues found!` |
| `dart format --set-exit-if-changed lib test` | Lolos | `Formatted 34 files (0 changed)` |
| `flutter test` | Lolos | 15 test lulus di `feat/notes-title-validation`, 13 test di `develop` |
| PR kecil di-merge lewat review | Belum | PR [#6](https://github.com/kmilaz/244107020111-mobile-course/pull/6) terbuka, CI hijau, menunggu approval akun kedua |
| Komentar review ditindaklanjuti | Sebagian | 1 temuan test diterapkan di PR, 3 temuan menjadi issue lanjutan; rekap di `docs/review-sejawat.md` |

### Peta issue dan PR

| Issue | Branch | PR | Status |
| --- | --- | --- | --- |
| [#1](https://github.com/kmilaz/244107020111-mobile-course/issues/1) Judul catatan bisa dikosongkan saat mengubah catatan | `feat/notes-title-validation` | [#6](https://github.com/kmilaz/244107020111-mobile-course/pull/6) | Menunggu approval |
| [#2](https://github.com/kmilaz/244107020111-mobile-course/issues/2) Kegagalan simpan dan sync tidak ditampilkan ke pengguna | belum ada | belum ada | Terbuka, paruh kedua |
| [#3](https://github.com/kmilaz/244107020111-mobile-course/issues/3) Aturan judul kosong diduplikasi di UI | belum ada | belum ada | Terbuka, paruh kedua |
| [#4](https://github.com/kmilaz/244107020111-mobile-course/issues/4) Import lintas fitur: presentation notes mengimpor presentation posts | belum ada | belum ada | Terbuka, paruh kedua |
| [#5](https://github.com/kmilaz/244107020111-mobile-course/issues/5) `SyncNotes` menelan kegagalan per catatan | belum ada | belum ada | Terbuka, paruh kedua |

Rincian temuan terbuka ada di `docs/review-checklist.md` bagian 4.

### Perubahan pada PR ini

**Masalah.** Catatan baru menolak judul kosong, tetapi catatan lama bisa diubah menjadi judul kosong. Aturannya hanya hidup di `AddNote`, sehingga jalur ubah lolos tanpa validasi. Pengguna dapat menyimpan catatan tanpa judul lewat halaman detail.

**Solusi.** Aturan dipindah ke satu fungsi domain, `normalizeNoteTitle` di `lib/features/notes/domain/note_title.dart`. `AddNote` dan `UpdateNote` memanggil fungsi yang sama, jadi kedua jalur tidak bisa lagi berbeda aturan. `UpdateNote` mengembalikan `LocalFailure('Judul catatan tidak boleh kosong')` sebelum menyentuh repository.

**Cara uji.**

```bash
cd 08-week-8-mid-project-review
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

Uji manual di emulator: buka catatan, kosongkan judul, tekan Simpan. Data tidak tersimpan dan halaman detail tetap terbuka, tanpa crash. Pesan `Judul catatan tidak boleh kosong` belum tampil di UI karena kegagalan `Failure` dari notifier belum ditangani — tercatat sebagai issue terbuka di `docs/review-checklist.md` bagian 4.

Bukti sebelum dan sesudah perbaikan:

| Sebelum | Sesudah |
| --- | --- |
| `screenshots/bug-judul-kosong.png` — judul kosong tersimpan, SnackBar `Tersimpan lokal` muncul | `screenshots/sesudah-perbaikan.png` — penyimpanan ditolak, halaman tetap di tempat |

**Bukti test.** Test `menolak judul kosong tanpa menyentuh repository` gagal pada kode sebelum perbaikan dan lulus setelahnya. Jumlah test naik dari 13 menjadi 15.

### Fitur utama

Aplikasi catatan offline-first: catatan tetap bisa dibaca dan ditulis tanpa internet, lalu disinkronkan saat online.

- Preferensi tema gelap/terang dan waktu terakhir dibuka (SharedPreferences)
- CRUD catatan persisten (SQLite), diurutkan `updated_at` terbaru
- Badge "belum tersinkron" per baris dan chip ringkasan antrean
- Antrean sinkronisasi yang menandai bersih per catatan
- Cache-first read untuk daftar posts, lengkap dengan label asal data
- Toggle Force offline untuk demo deterministik
- Halaman detail `/note/:id` dan empat state UI (loading, error, empty, success)

### Stack teknologi

- Flutter 3.47.2 (Dart 3.13.2)
- flutter_riverpod 3.4.3 untuk state dan dependency injection
- go_router 18.0.2
- sqflite 2.4.4+1
- shared_preferences 2.5.6
- dio 5.11.1
- flutter_test

### Cara menjalankan

```bash
cd 08-week-8-mid-project-review
flutter pub get
flutter run
```

### Struktur folder

```
08-week-8-mid-project-review/
├── lib/                     # aplikasi minggu 7 (feature-first clean architecture)
├── test/                    # test domain, format, provider, dan sync
├── docs/
│   ├── review-checklist.md  # audit riwayat, kesiapan, checklist reviewer
│   ├── ai-review-vs-keputusan.md
│   └── review-sejawat.md
├── screenshots/
│   ├── status-paruh-semester.png
│   ├── bug-judul-kosong.png
│   └── sesudah-perbaikan.png
└── README.md
```

### Bukti mesin hijau

Diukur pada branch `feat/notes-title-validation`:

```
$ flutter analyze
No issues found! (ran in 16.1s)

$ dart format --set-exit-if-changed lib test
Formatted 34 files (0 changed) in 0.12 seconds.

$ flutter test
00:00 +15: All tests passed!
```

CI menjalankan tiga pemeriksaan yang sama pada setiap Pull Request dan pada push ke `develop`, lewat `.github/workflows/ci.yml`. Bukti: [run 49100703973](https://github.com/kmilaz/244107020111-mobile-course/actions/runs/49100703973) hijau pada commit `3177f9e`.

### Screenshot

![Status paruh semester](screenshots/status-paruh-semester.png)

### Dokumen pendukung

- `docs/review-checklist.md` — audit riwayat, tabel penulisan ulang commit, kesiapan tengah semester, temuan terbuka, checklist reviewer.
- `docs/ai-review-vs-keputusan.md` — prompt review AI, lima temuan, bukti verifikasi, dan keputusan akhir.
- `docs/review-sejawat.md` — rekap sesi review, lima temuan reviewer, dan keputusan approve.

### Catatan

Branch `develop` dan `feat/notes-title-validation` sudah di-push. PR [#6](https://github.com/kmilaz/244107020111-mobile-course/pull/6) terbuka ke `develop`, dan CI `verify` hijau (analyze, format, test) pada commit `3177f9e`.

Review sudah diposting sebagai komentar review, bukan approval, karena akun yang sama tidak bisa menekan Approve pada PR-nya sendiri. Langkah tersisa: approval dari akun kedua, atau merge setelah temuan ditindaklanjuti dengan alasan yang dicatat. Setelah merge, kolom tindak lanjut di `docs/review-checklist.md` bagian 6 dan status PR di tabel atas diperbarui.

CI memakai Flutter 3.47.2 yang dipatok di `.github/workflows/ci.yml`, sama dengan versi verifikasi lokal. Tanpa pin, runner memakai stable 3.50.3 yang sudah menandai `package:flutter/material.dart` deprecated dan membuat `flutter analyze` gagal.
