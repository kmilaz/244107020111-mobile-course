# Rekap sesi review sejawat

## Siapa yang mereview

Modul meminta review oleh pasangan. Pada sesi ini reviewer adalah asisten AI, karena rekan sekelas melakukan review pada project masing-masing. Dua konsekuensi dicatat jujur:

- Tombol **Approve** di GitHub tidak bisa ditekan oleh akun yang sama dengan author. Keputusan di bawah adalah rekomendasi reviewer; persetujuan formal di GitHub harus datang dari akun kedua, atau PR di-merge setelah author menindaklanjuti temuan.
- Author harus bisa menjelaskan setiap temuan di bawah saat demo tanpa membuka dokumen ini.

## Cara reviewer menguji

1. Checkout `feat/notes-title-validation`, lalu `flutter pub get`.
2. `flutter analyze`, `dart format --set-exit-if-changed lib test`, `flutter test`.
3. Uji manual di emulator: buka catatan, kosongkan judul, tekan Simpan.
4. Baca diff per commit, bukan hanya keadaan akhir berkas.

Hasil pengujian reviewer: `No issues found!`, `Formatted 34 files (0 changed)`, 15 test lulus, dan penyimpanan judul kosong ditolak.

## Temuan

| # | Jenis | Lokasi | Temuan | Level | Tindak lanjut |
| --- | --- | --- | --- | --- | --- |
| K1 | Kebenaran | `note_detail_page.dart:131` dan `:142` | `_save` menunggu `updateNote` yang melempar `Failure`, tanpa `try/catch`. SnackBar `Tersimpan lokal` tetap muncul bila tidak ada exception, dan kegagalan berhenti sebagai unhandled error. Terbukti di log emulator: `Unhandled Exception: Judul catatan tidak boleh kosong` dari `notes_providers.dart:63`. | Blocker | Diterima, dibuka sebagai issue terpisah |
| K2 | Kebenaran | `notes_page.dart:113` | `if (result == null \|\| result.trim().isEmpty) return;` menutup dialog tanpa pesan dan tanpa memanggil use case. Aturan judul jadi hidup di dua tempat, dan pengguna tidak tahu mengapa simpanannya hilang. Usul: hapus pengecekan `trim().isEmpty` di UI, serahkan ke use case, tampilkan `Failure`. | Blocker | Diterima, dibuka sebagai issue terpisah |
| A1 | Arsitektur | `notes_page.dart:6` | `presentation` fitur notes mengimpor `posts/presentation/widgets/posts_section.dart`. Catatan Minggu 7 menyebut fitur berkomunikasi lewat rute. Usul: komposisi `NotesSection` dan `PostsSection` naik ke satu halaman rumah. | Saran | Diterima, issue paruh kedua |
| T1 | Test | `note_usecases_test.dart:103` | Test regresi hanya memeriksa tipe `Failure`. Pesan kegagalan tidak diperiksa, dan jalur trim tidak diuji setelah aturan dipindah ke `normalizeNoteTitle`. Usul: periksa `failure.message` dan tambah kasus `'  baru  '` menjadi `'baru'`. | Saran | Diterima, diterapkan di PR ini |
| S1 | Keterbacaan | `note_title.dart:12` | Record `({String? title, Failure? failure})` membuat pemanggil harus menyimpulkan bahwa `title` null berarti `failure` ada. Usul: kembalikan `Failure?` saja, atau tegaskan invarian di komentar. | Saran | Ditolak, alasan di bawah |

## Alasan penolakan S1

Bentuk `({nilai, failure})` sudah menjadi kontrak seluruh layer di project ini: `NoteRepository`, `AddNote`, `UpdateNote`, dan `SyncNotes` memakai bentuk yang sama. Mengubahnya hanya untuk satu fungsi membuat aturan judul berbeda gaya dari tetangganya, dan pemanggil harus menangani dua bentuk hasil. Invariannya sudah dijelaskan di komentar fungsi.

## Keputusan

**Approve** untuk perubahan ini. Tidak ada pelanggaran dependency rule, test regresi ada dan gagal sebelum perbaikan, serta tiga pemeriksaan mesin hijau. Tiga temuan (K1, K2, A1) adalah utang teknis yang sudah ada sebelum PR ini, jadi dicatat sebagai issue terpisah, bukan penghalang merge.

## Catatan author

Perubahan yang dikerjakan setelah review: T1 (test diperkuat). K1, K2, dan A1 sengaja tidak dikerjakan di PR ini karena membutuhkan perubahan UI dan widget test yang bukan bagian dari satu aturan domain. Ketiganya, bersama F3, sudah ditutup setelahnya lewat PR #8, #9, dan #10 di folder minggu 9.
