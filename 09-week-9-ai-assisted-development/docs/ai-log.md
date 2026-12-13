# AI log — pencarian judul catatan

Catatan ini merekam prompt, keluaran AI, bukti verifikasi, dan keputusan terima atau tolak. Semua keputusan bisa dijelaskan tanpa membuka dokumen ini.

## 1. Prompt (formula 5 slot)

```text
Peran   : senior Flutter dev
Konteks : project offline notes, feature-first (presentation -> domain <- data),
          Riverpod 3.4.3, sqflite 2.4.4+1, dio 5.11.1, Flutter 3.47.2
Tugas   : tambah pencarian judul catatan di halaman daftar + empty state
Batas   : jangan ubah arsitektur, jangan panggil SQLite dari widget,
          maksimal 80 baris, sertakan 1 test sukses dan 1 test gagal
Output  : kode + test + cara uji
```

Konteks yang ditempel: struktur folder `lib/features/notes/{domain,data,presentation}`, kontrak `NoteRepository`, entity `Note`, dan versi package dari `pubspec.yaml`.

Konteks yang sengaja tidak ditempel: token FCM, isi database, dan seluruh repo. Tidak ada secret di prompt.

## 2. Keluaran awal AI (draf v1)

```dart
import '../entities/note.dart';

List<Note> filterNotesByTitle(List<Note> notes, String query) {
  if (query.isEmpty) return notes;
  return notes.where((note) => note.title.contains(query)).toList();
}
```

## 3. Verifikasi: dua masalah terbukti

Masalah pertama terlihat saat test dijalankan, bukan saat kode dibaca. Import `../entities/note.dart` salah kedalaman folder, sehingga `flutter test test/note_search_test.dart` berhenti dengan `Error: Type 'Note' not found`. Entity ada di `domain/entities/`, bukan satu tingkat di atas `domain/`.

Masalah kedua baru muncul setelah import dibetulkan. Fungsi memakai `query.isEmpty` dan `title.contains(query)` tanpa normalisasi, sehingga pencocokan membedakan huruf besar/kecil dan tidak mengabaikan spasi di tepi query. Tiga test langsung merah: query `belanja` hanya menemukan satu dari dua catatan, query `  rapat  ` tidak menemukan apa pun, dan query yang hanya berisi spasi mengembalikan daftar kosong.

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

Ini pola "logika yakin tapi salah": kode terlihat wajar, lolos pembacaan sekilas, tetapi gagal pada data campuran huruf besar/kecil dan pada query yang hanya berisi spasi.

## 4. Perbaikan (v2)

```dart
List<Note> filterNotesByTitle(List<Note> notes, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return notes;
  return notes
      .where((note) => note.title.toLowerCase().contains(normalized))
      .toList();
}
```

Normalisasi dilakukan sekali di domain, bukan di widget. Query yang kosong setelah di-trim berarti "tanpa filter", bukan "tidak ada hasil" — perbedaan itu yang menentukan empty state mana yang tampil.

## 5. Review AI atas hasil (3 temuan)

Temuan pertama adalah cacat draf di atas: filter membedakan huruf besar/kecil dan tidak men-trim query. Levelnya blocker, diterima, dan diperbaiki. Buktinya tiga test merah sebelum perbaikan dan test yang sama hijau sesudahnya.

Temuan kedua menyarankan memindahkan query ke `notesProvider` agar hanya ada satu sumber state. Saran ini ditolak. `notesProvider` adalah state data berupa `AsyncNotifier` yang memuat dari SQLite, sedangkan query adalah state presentasi. Menggabungkannya membuat setiap ketikan membangun ulang notifier dan memicu muat ulang database.

Temuan ketiga menyarankan debounce 300 ms pada kolom pencarian. Saran ini juga ditolak. Penyaringan berjalan di memori atas puluhan catatan tanpa I/O, sehingga debounce hanya menambah timer, status loading, dan test yang rapuh tanpa manfaat terukur.

## 6. Refactor yang dikerjakan

- Aturan pencarian pindah ke `lib/features/notes/domain/note_search.dart`, Dart murni tanpa Flutter
- Daftar dan dua keadaan kosongnya dipisah ke `lib/features/notes/presentation/widgets/notes_list.dart` supaya bisa diuji tanpa database, Riverpod, atau jaringan
- Halaman hanya menyambungkan provider, query, dan navigasi; tidak ada `where(...)` di widget
- Query disimpan di `noteQueryProvider` (`Notifier<String>`), bukan di dalam widget, agar bisa dipakai ulang dan diuji

## 7. Bukti mesin dan uji manual

```text
flutter analyze                              -> No issues found!
dart format --set-exit-if-changed lib test   -> Formatted 38 files (0 changed)
flutter test                                 -> 22 test lulus
```

Uji manual di emulator Android memakai tiga catatan: Rapat kampus, Belanja sayur, dan Belanja bulanan. Tanpa query, ketiganya tampil (`screenshots/daftar-semua.png`). Dengan query `belanja`, dua catatan cocok tampil dan Rapat kampus tersembunyi (`screenshots/search-cocok.png`). Dengan query `zzz`, layar menampilkan `Tidak ada catatan yang cocok dengan "zzz"` (`screenshots/search-kosong.png`).
