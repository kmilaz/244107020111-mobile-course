# Review AI vs keputusan final

Dokumen ini merekam review awal oleh AI pada PR `feat/notes-title-validation`, bukti verifikasi setiap temuan, dan keputusan yang diambil. Keputusan akhir tetap milik author.

## Prompt yang dipakai

```text
Review PR Flutter ini sebagai senior Flutter dev.
Konteks: feature-first Clean Architecture (presentation -> domain <- data),
Riverpod, GoRouter, SQLite + Dio.
Fokus: kebenaran, arsitektur, dan test. Abaikan style.
Berikan 5 temuan teratas + level (blocker/saran) + alasan +
usulan potongan kode perbaikan.
```

## Lima temuan

| # | Temuan | Level | Verifikasi | Keputusan |
| --- | --- | --- | --- | --- |
| 1 | `UpdateNote` tidak menegakkan aturan judul tidak kosong, padahal `AddNote` menegakkan | Blocker | Test `menolak judul kosong tanpa menyentuh repository` gagal pada commit basis: `Expected: false, Actual: true` pada `result.ok`, dan repository menerima entity. Reproduksi manual: buka catatan, kosongkan judul, Simpan | Diterima, diperbaiki di PR ini |
| 2 | Kegagalan simpan dan sync tidak ditampilkan ke pengguna | Blocker | `notes_providers.dart:43-98` melempar `Failure`; `notes_page.dart:127` dan `note_detail_page.dart:131` menunggu tanpa `try/catch`, lalu `note_detail_page.dart:142` tetap menampilkan SnackBar sukses | Diterima sebagai temuan, ditunda ke issue terpisah |
| 3 | `presentation` fitur notes mengimpor `presentation` fitur posts | Saran | `notes_page.dart:6` mengimpor `posts/presentation/widgets/posts_section.dart`; catatan Minggu 7 menyebut fitur berkomunikasi lewat rute | Diterima sebagai temuan, ditunda ke issue paruh kedua |
| 4 | Pindahkan validasi judul ke `Note` sebagai constructor yang melempar, agar semua jalur otomatis terlindungi | Saran | Tidak ada pembuktian yang bisa dijalankan: sifatnya usulan desain | Ditolak |
| 5 | Tambahkan `toMap()`/`fromMap()` pada entity `Note` agar simpan dan validasi lebih ringkas | Saran | Tidak ada pembuktian yang bisa dijalankan: sifatnya usulan desain | Ditolak |

## Alasan penolakan

**Temuan 4 ditolak.** Constructor yang melempar mengubah kontrak domain: seluruh use case, repository, dan pemanggil di project ini memakai bentuk `({nilai, failure})` dan tidak melempar exception. Entity juga dipakai untuk membaca data lama, sehingga data yang sudah tersimpan dengan judul kosong akan membuat pembacaan gagal. Aturan judul adalah aturan *operasi* tambah dan ubah, bukan invarian pembentukan entity, jadi tempatnya tetap di use case.

**Temuan 5 ditolak.** Mapping ke bentuk storage adalah tanggung jawab model di layer data, sesuai pemisahan `Note` (entity) dan `NoteModel` (model) yang ditetapkan Minggu 7. Menaruh `toMap` di entity membuat domain tahu bentuk tabel SQLite, yaitu ketergantungan keluar dari domain.

## Mengapa temuan 2 dan 3 tidak masuk PR ini

Keduanya benar, tetapi memasukkan ketiganya ke satu PR akan melewati batas satu perubahan logis dan 300 baris. PR ini hanya menegakkan satu aturan domain dan menambahkan satu test regresi. Temuan 2 dan 3 dicatat sebagai issue paruh kedua di `README.md` dan `docs/review-checklist.md` bagian 4.

## Bukti verifikasi yang disimpan

- Test regresi: `test/note_usecases_test.dart` bagian `UpdateNote (aturan: updatedAt = now, wajib dirty)`.
- Sebelum perbaikan: 13 test, 1 gagal pada kode yang tidak diubah.
- Sesudah perbaikan: `flutter test` → `00:00 +14: All tests passed!`
- `flutter analyze` → `No issues found!`
- `dart format --output=none --set-exit-if-changed lib test` → `Formatted 34 files (0 changed)`

Bukti di emulator Android:

- Sebelum perbaikan (`screenshots/bug-judul-kosong.png`): judul dikosongkan, Simpan ditekan, daftar menampilkan baris tanpa judul dan SnackBar `Tersimpan lokal - masih menunggu sync`. Bug terkonfirmasi di aplikasi, bukan hanya di test.
- Sesudah perbaikan (`screenshots/sesudah-perbaikan.png`): Simpan ditekan lagi, baris tidak berubah, halaman detail tetap terbuka, aplikasi tidak crash.
- Log emulator sesudah perbaikan: `Unhandled Exception: Judul catatan tidak boleh kosong` dari `NotesNotifier.updateNote` (`notes_providers.dart:63`) lewat `_save` (`note_detail_page.dart:131`). Baris ini bukti temuan 2: aturan sudah menahan penyimpanan, tetapi kegagalannya belum sampai ke pengguna.

## Catatan demo

Saat mempertanggungjawabkan PR, setiap temuan di tabel harus bisa dijelaskan tanpa membuka dokumen ini: apa yang salah, di mana, buktinya apa, dan mengapa keputusannya diterima atau ditolak.
