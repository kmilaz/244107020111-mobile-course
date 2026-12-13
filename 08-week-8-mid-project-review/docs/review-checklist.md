# Checklist mid review — Minggu 8

Dokumen kerja untuk menilai kesiapan paruh semester. Setiap baris memuat bukti, bukan klaim.

## 1. Audit riwayat

Perintah yang dijalankan pada repository sebelum branch `develop` dibuat:

```bash
git log --oneline -15
git branch -a
git status
```

Temuan:

| Temuan | Bukti | Tindakan |
| --- | --- | --- |
| Semua commit langsung ke `main` | `git branch -a` hanya menampilkan `main` dan `origin/main` | `main` dilindungi; semua kerja berikutnya lewat `develop` |
| Tidak pernah ada branch fitur | `git log --oneline --merges` menghasilkan 0 merge | branch `feature/*` dan `fix/*` dipakai mulai minggu ini |
| Satu commit memuat dua fitur | `2a760d8` mengubah 24 berkas, 617 baris ditambah, 353 dihapus, mencakup `posts` **dan** `preferences` | dipecah per fitur agar bisa direview dan di-revert sendiri |
| Tipe commit keliru untuk konfigurasi build | `fd15650 chore: matikan kompilasi inkremental Kotlin` | seharusnya `build(android): ...` |
| Cakupan commit test tidak jelas | `184e004 test: unit test use case dengan repository palsu` (136 baris) | sebutkan use case yang diuji dan alasan repository palsu |
| Belum ada CI dan template PR | `.github/` hanya berisi berkas bawaan editor | ditambahkan `ci.yml` dan `pull_request_template.md` |
| Tidak ada issue yang tertutup PR | riwayat tidak memuat referensi `#<nomor>` | mulai dari issue, tutup lewat `Closes #` |

Working tree bersih saat audit: `git status` tanpa keluaran.

## 2. Tiga pesan commit ditulis ulang

| Sebelum | Sesudah | Alasan |
| --- | --- | --- |
| `refactor: terapkan clean architecture pada fitur posts dan preferences` | `refactor(posts): pindahkan fitur ke feature-first` lalu `refactor(preferences): pindahkan fitur ke feature-first` | Satu commit untuk dua fitur tidak bisa direview < 15 menit dan tidak bisa di-revert sendiri. Dua commit dengan scope jelas memisahkan blast radius. |
| `test: unit test use case dengan repository palsu` | `test(notes): uji AddNote dan UpdateNote dengan repository perekam` | Summary lama tidak menyebut objek yang diuji. Pembaca harus membuka diff untuk tahu use case mana yang dicakup. |
| `chore: matikan kompilasi inkremental Kotlin untuk path lintas drive` | `build(android): matikan kompilasi inkremental Kotlin lintas drive` | Ini perubahan konfigurasi Gradle, bukan pekerjaan pemeliharaan umum. Tipe `build` membuat riwayat bisa disaring. |

## 3. Kesiapan tengah semester

| Item | Bukti | Status |
| --- | --- | --- |
| Struktur feature-first | `lib/features/{notes,posts,preferences}/{domain,data,presentation}` ada dan terisi | Lolos |
| `domain` steril dari framework | 10 berkas di `features/*/domain`; pencarian `package:flutter\|package:dio\|package:sqflite\|package:shared_preferences\|package:go_router` menghasilkan 0 | Lolos |
| `presentation` tidak menyentuh data mentah | pencarian `Dio(\|openDatabase\|getDatabasesPath\|SharedPreferences.getInstance\|jsonDecode` menghasilkan 1 baris: `posts_providers.dart` merakit `PostRepositoryImpl` sebagai *composition root* | Lolos, dengan catatan |
| `flutter analyze` bersih | `No issues found!` | Lolos |
| `dart format` rapi | `Formatted 34 files (0 changed)` pada `lib test` | Lolos |
| `flutter test` hijau | 15 test lulus di `feat/notes-title-validation`, 13 di `develop` | Lolos |
| README memuat status, peta issue/PR, cara menjalankan | `README.md` folder ini | Lolos |
| Screenshot tersedia | `screenshots/status-paruh-semester.png` | Lolos |
| PR kecil di-merge lewat review sejawat | PR [#6](https://github.com/kmilaz/244107020111-mobile-course/pull/6) di-merge ke `develop` dengan squash pada 13 Desember 2026 | Lolos |
| Komentar review ditindaklanjuti | 1 temuan test diterapkan, 3 temuan menjadi issue #2–#4, 1 saran ditolak; rekap di `docs/review-sejawat.md` | Lolos |

## 4. Temuan terbuka (dicatat, belum dikerjakan)

Bukan bagian PR minggu ini, tetapi harus masuk peta issue paruh kedua:

1. **Import lintas fitur di presentation.** `notes_page.dart:6` mengimpor `posts/presentation/widgets/posts_section.dart`. Catatan minggu 7 menyebut fitur berkomunikasi lewat rute, bukan saling mengimpor. Perbaikan yang mungkin: komposisi `NotesSection` dan `PostsSection` naik ke satu halaman rumah.
2. **Kegagalan simpan/sync tidak ditampilkan.** `notes_page.dart` memanggil `sync()` dan `note_detail_page.dart` memanggil `updateNote()` tanpa menangkap `Failure`; notifier melempar, sehingga kegagalan menjadi unhandled error dan SnackBar sukses bisa tetap muncul.
3. **`SyncNotes` menelan kegagalan per catatan.** `continue` pada `markSynced` yang gagal membuat hasil hanya berisi jumlah sukses, tanpa informasi berapa yang tertinggal.

Ketiganya sengaja tidak digabung ke PR validasi judul, karena PR harus tetap satu perubahan logis di bawah 300 baris.

## 5. Checklist untuk reviewer sejawat

Jalankan sendiri, jangan percaya klaim author:

- [ ] `git fetch origin && git checkout feat/notes-title-validation`, lalu `flutter pub get`
- [ ] `flutter analyze`, `dart format --set-exit-if-changed lib test`, dan `flutter test` di folder `08-week-8-mid-project-review`
- [ ] Uji manual: buka catatan, kosongkan judul, tekan Simpan. Penyimpanan harus ditolak dan halaman tetap terbuka. Pesan error di UI memang belum tampil — itu temuan terbuka nomor 2, jadi jangan dianggap bug baru.
- [ ] Tempel minimal 5 komentar: 2 kebenaran (null, state, error path, edge case), 1 arsitektur (import lintas layer, DI bocor, model bocor ke UI), 1 test (kasus sukses/gagal kurang), 1 keterbacaan.
- [ ] Setiap komentar memakai pola observasi → dampak → usulan konkret.
- [ ] Beri keputusan: **Approve** atau **Request changes**.

## 6. Status tindak lanjut

| Komentar reviewer | Tindak lanjut | Status |
| --- | --- | --- |
| T1 — test regresi tidak memeriksa pesan kegagalan dan jalur trim | Diterapkan di PR #6: assertion pesan dan kasus `'  baru  '` menjadi `'baru'` | Selesai, sudah di `develop` |
| K1 — kegagalan simpan tidak sampai ke pengguna | Diterima, dibuka sebagai [#2](https://github.com/kmilaz/244107020111-mobile-course/issues/2) | Terbuka |
| K2 — aturan judul diduplikasi di UI | Diterima, dibuka sebagai [#3](https://github.com/kmilaz/244107020111-mobile-course/issues/3) | Terbuka |
| A1 — import lintas fitur di `notes_page.dart` | Diterima, dibuka sebagai [#4](https://github.com/kmilaz/244107020111-mobile-course/issues/4) | Terbuka |
| S1 — record dua field nullable di `note_title.dart` | Ditolak: bentuknya mengikuti kontrak repository yang dipakai seluruh layer | Selesai |
