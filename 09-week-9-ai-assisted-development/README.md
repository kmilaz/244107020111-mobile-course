# Minggu 9 — AI-Assisted Development / Vibe Coding

### Tujuan

Codelab ini menambah satu fitur kecil pada project yang sudah lolos review Minggu 8, lalu memakai AI sebagai pembuat draf. Yang dinilai bukan banyaknya kode yang dihasilkan, melainkan kemampuan membaca, memverifikasi, menguji, merapikan, dan menjelaskan hasilnya. Fitur yang dipilih adalah pencarian judul catatan di halaman daftar, lengkap dengan empty state.

---

### Fitur Utama

Aplikasi tetap Offline Notes dari Minggu 8. Tambahan minggu ini hanya satu: kolom pencarian di bawah sakelar Force offline.

- Pencarian berjalan di memori atas daftar yang sudah dimuat, tanpa query baru ke SQLite
- `belanja` menemukan `Belanja bulanan`; pencocokan tidak membedakan huruf besar/kecil
- Spasi di awal dan akhir query diabaikan, sehingga `  rapat  ` sama dengan `rapat`
- Query kosong atau hanya spasi berarti tanpa filter, bukan tanpa hasil
- Bila tidak ada yang cocok, layar menampilkan `Tidak ada catatan yang cocok dengan "<query>"`
- Saat pencarian aktif, chip antrean dan badge "belum tersinkron" tetap menghitung seluruh catatan, karena keduanya soal sinkronisasi, bukan soal filter

---

### Stack Teknologi

- Flutter 3.47.2 (Dart 3.13.2)
- flutter_riverpod 3.4.3
- go_router 18.0.2
- sqflite 2.4.4+1
- shared_preferences 2.5.6
- dio 5.11.1
- flutter_test

---

### Cara Menjalankan

```bash
cd 09-week-9-ai-assisted-development
flutter pub get
flutter run
```

Pemeriksaan:

```bash
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

---

### Hasil yang Dicapai

#### Prompt dan Konteks

Prompt disusun dengan lima slot: peran, konteks, tugas, batas, dan bentuk keluaran. Peran diisi "senior Flutter dev", konteks menyebut arsitektur feature-first beserta versi package yang benar-benar dipakai (`Riverpod 3.4.3`, `sqflite 2.4.4+1`, `dio 5.11.1`), tugas dibatasi pada pencarian judul dan empty state, sedangkan batas menyebut hal yang tidak boleh diubah: jangan ubah arsitektur, jangan panggil SQLite dari widget, maksimal 80 baris, sertakan satu test sukses dan satu test gagal.

Konteks yang ditempel hanya bagian yang relevan: struktur folder `lib/features/notes/`, kontrak `NoteRepository`, dan entity `Note`. Token FCM, isi database, dan seluruh repo sengaja tidak ditempel. Tidak ada secret di prompt.

#### Keluaran AI dan Dua Cacat yang Terbukti

Draf pertama terlihat wajar saat dibaca, tetapi gagal dua kali saat dijalankan. Cacat pertama adalah import yang salah kedalaman: AI menulis `import '../entities/note.dart'`, padahal berkas entity berada di `domain/entities/`, sehingga `flutter test` berhenti dengan `Error: Type 'Note' not found`.

Cacat kedua lebih halus. Setelah import dibetulkan, fungsi memakai `query.isEmpty` dan `title.contains(query)` tanpa normalisasi. Tiga test langsung merah: query `belanja` hanya menemukan satu dari dua catatan, query berspasi `  rapat  ` tidak menemukan apa pun, dan query yang hanya berisi spasi mengembalikan daftar kosong padahal seharusnya tanpa filter.

```text
00:00 +0 -1: filterNotesByTitle mengabaikan huruf besar dan kecil
  Expected: an object with length of <2>
    Actual: [Belanja bulanan]
     Which: has length of <1>

00:00 +1 -3: filterNotesByTitle query kosong atau hanya spasi mengembalikan semua catatan
  Expected: an object with length of <3>
    Actual: []
     Which: has length of <0>
```

Perbaikannya menormalisasi query sekali di domain, lalu memakai hasil normalisasi itu untuk memfilter. Query yang kosong setelah di-trim berarti "tanpa filter", bukan "tidak ada hasil" — perbedaan itu yang menentukan empty state mana yang tampil.

```dart
List<Note> filterNotesByTitle(List<Note> notes, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return notes;
  return notes
      .where((note) => note.title.toLowerCase().contains(normalized))
      .toList();
}
```

#### Refactor ke Layer yang Benar

Aturan pencarian diletakkan di `lib/features/notes/domain/note_search.dart` sebagai fungsi Dart murni, tanpa Flutter, Dio, maupun SQLite. Halaman tidak lagi menyaring sendiri: ia hanya membaca `noteQueryProvider` dan menyerahkan daftar ke widget. Query disimpan di `Notifier<String>` karena ia state presentasi, bukan state data.

Daftar dan dua keadaan kosongnya dipisah ke `lib/features/notes/presentation/widgets/notes_list.dart`. Pemisahan itu yang membuat empty state bisa diuji tanpa database, tanpa Riverpod, dan tanpa jaringan.

#### Saran AI yang Ditolak

Dua saran lain dari review AI ditolak dengan alasan tertulis. Saran pertama adalah memindahkan query ke `notesProvider` agar hanya ada satu sumber state. Saran itu ditolak karena `notesProvider` adalah `AsyncNotifier` yang memuat data dari SQLite; menaruh query di sana membuat setiap ketikan membangun ulang notifier dan memicu muat ulang database. Saran kedua adalah menambahkan debounce 300 ms. Penyaringan berjalan di memori atas puluhan catatan tanpa I/O, sehingga debounce hanya menambah timer, status loading, dan test yang rapuh tanpa manfaat terukur.

#### Testing

Sebanyak 22 test lulus, tujuh di antaranya baru untuk fitur ini. Empat test domain menutup pencocokan tanpa beda huruf besar/kecil, spasi di tepi query, query tanpa hasil, serta query kosong dan yang hanya berisi spasi. Tiga test widget menutup empty state pencarian yang menyebut query, empty state biasa saat daftar memang kosong, dan tampilan judul catatan yang cocok.

`flutter analyze` selesai tanpa temuan, dan `dart format --set-exit-if-changed lib test` melaporkan 38 berkas tanpa perubahan.

#### Uji Manual di Emulator

Tiga catatan dibuat di emulator Android (Rapat kampus, Belanja sayur, Belanja bulanan), lalu kolom pencarian diuji pada tiga keadaan. Tanpa query, ketiga catatan tampil. Dengan query `belanja`, hanya dua catatan berjudul Belanja yang tersisa dan Rapat kampus tersembunyi. Dengan query `zzz`, layar menampilkan `Tidak ada catatan yang cocok dengan "zzz"`.

![Tanpa query: tiga catatan tampil](screenshots/daftar-semua.png)

![Query belanja: dua catatan cocok, Rapat kampus tersembunyi](screenshots/search-cocok.png)

![Query zzz: empty state pencarian](screenshots/search-kosong.png)

#### Refleksi

1. Satu halusinasi AI apa yang Anda temukan dan bagaimana membuktikannya?
> Dua, dan keduanya terbukti lewat perintah yang bisa diulang. Import `../entities/note.dart` salah kedalaman folder sehingga `flutter test` berhenti dengan `Type 'Note' not found`. Yang kedua lebih berbahaya karena kodenya terlihat benar: `contains` tanpa normalisasi. Buktinya tiga test merah pada data campuran huruf besar/kecil dan pada query berspasi; setelah normalisasi ditambahkan, test yang sama menjadi hijau.

2. Prompt mana yang paling membantu dan apa yang Anda ubah?
> Prompt lima slot dengan batas yang tegas: maksimal 80 baris, jangan panggil SQLite dari widget, sertakan satu test sukses dan satu test gagal. Yang saya ubah dari prompt pertama adalah menambahkan versi package yang benar-benar ada di `pubspec.yaml` dan menyebut aturan yang tidak boleh dilanggar, karena tanpa itu draf cenderung menyaring data langsung di widget.

3. Satu refactor apa yang Anda lakukan pada kode AI?
> Penyaringan dipindah dari widget ke fungsi murni di domain. Efeknya bukan sekadar kerapian: aturan itu sekarang bisa diuji tanpa widget, dan empty state bisa diuji tanpa database maupun Riverpod. Halaman tinggal menyambungkan provider, query, dan navigasi.

4. Keputusan terima/tolak mana yang paling sulit?
> Menolak saran memindahkan query ke `notesProvider` dan menambahkan debounce. Keduanya terdengar seperti praktik yang lazim, tetapi keduanya menambah state asinkron pada pekerjaan yang seluruhnya berjalan di memori. Menolaknya menjaga pemisahan state data dan state presentasi tetap jelas.

---

#### Perbaikan dari Review Minggu 8

Empat temuan review minggu 8 ditutup di folder ini. Temuan pertama, kegagalan simpan dan sync tidak sampai ke pengguna (#2): notifier kini mengembalikan `Failure` sebagai nilai, bukan melempar, sehingga halaman daftar dan halaman detail bisa menampilkan pesannya lewat SnackBar. Temuan kedua, aturan judul diduplikasi di UI (#3): pengecekan `trim().isEmpty` di dialog tambah dihapus, sehingga penolakan judul kosong hanya berasal dari use case.

Temuan ketiga, `SyncNotes` menelan kegagalan per catatan (#5): use case kini menghitung jumlah yang gagal dan mengembalikannya bersama jumlah terkirim, sehingga halaman bisa membedakan antrean kosong dari kiriman yang seluruhnya ditolak. Catatan yang gagal tetap bertanda `dirty` dan dicoba lagi pada sync berikutnya.

Temuan keempat, import lintas fitur (#4): halaman catatan tidak lagi mengimpor widget dari fitur posts. Halaman menerima widget tambahan lewat parameter `footer`, dan router sebagai composition root yang merakitnya. Pencarian import lintas fitur pada layer presentation sekarang menghasilkan nol.

Empat test baru mengunci kontrak notifier: `add` dan `updateNote` mengembalikan `Failure` tanpa melempar saat judul kosong, kegagalan repository dikembalikan sebagai nilai, dan `sync` mengembalikan jumlah beserta `Failure`. Satu test lagi memastikan catatan yang gagal sync tidak ditandai bersih. Di emulator, menekan Simpan dengan judul kosong pada dialog tambah menampilkan `Judul catatan tidak boleh kosong` tanpa mengubah daftar. Pada halaman detail, pesan yang sama muncul dan halaman tidak tertutup, sehingga pengguna tidak kehilangan ketikannya.

![Pesan judul kosong saat menambah catatan](screenshots/pesan-judul-kosong.png)

![Pesan saat penyimpanan perubahan ditolak](screenshots/pesan-simpan-ditolak.png)

---

### Catatan

Folder ini adalah salinan project Minggu 8 ditambah fitur pencarian, sesuai persiapan codelab yaitu menambah satu fitur kecil pada project yang sudah lolos review, bukan membuat project baru.

Kotak pencarian belum punya tombol hapus isi sehingga pengguna menghapus query dengan keyboard. Itu bukan bagian tugas minggu ini dan bisa menjadi issue terpisah bila diperlukan.
