# Minggu 12 — Pengujian dan Jaminan Kualitas

### Tujuan

Folder ini berisi aplikasi catatan offline dari minggu 11 yang ditambah pengujian untuk fitur utamanya: menambah, mengubah, dan menyimpan catatan. Tujuannya bukan mengejar angka cakupan setinggi mungkin, tetapi memastikan perilaku yang dipakai pengguna benar-benar diperiksa, termasuk saat input salah dan saat penyimpanan gagal.

---

### Cara menjalankan

```bash
cd 12-week-12-testing-quality-assurance
flutter pub get

# pengujian unit dan widget
flutter test

# laporan cakupan di coverage/lcov.info
flutter test --coverage

# pengujian integrasi, butuh emulator atau perangkat aktif
flutter test integration_test/app_test.dart -d emulator-5554

# pemeriksaan statis dan format
flutter analyze
dart format --output=none --set-exit-if-changed lib test integration_test
```

---


### Skenario yang diuji

Sebelum menulis test, saya catat dulu perilaku yang mau dijaga:

- Menambah catatan dengan judul valid. Pengguna menekan `Tambah`, mengisi judul, lalu menekan `Simpan`. Catatan baru muncul di daftar dan chip `belum sync` bertambah.
- Judul hanya spasi (kasus tepi). Dialog tetap menerima `'   '`, lalu domain menolak dengan pesan `Judul catatan tidak boleh kosong`. Repository tidak tersentuh dan jumlah catatan tidak berubah. Aturan yang sama diuji di halaman detail saat menyimpan judul kosong.
- Repository gagal menyimpan (kegagalan). Repository palsu mengembalikan `Failure('database penuh')`. Pesannya muncul sebagai SnackBar, daftar tidak berubah, dan halaman detail tetap terbuka.
- Keadaan lain yang sekiranya bisa rusak: database gagal dibaca menampilkan pesan error, dialog yang dibatalkan tidak menambah catatan, dan id catatan yang tidak ada menampilkan `Catatan tidak ditemukan` dengan tombol simpan nonaktif.

Pengujian unit untuk aturan domain (`note_title`, `note_search`, `add_note`, `update_note`, `sync_notes`, `assistant_rules`) sudah ada dari minggu sebelumnya, jadi tinggal ikut dijalankan.

---

### Fake repository

Pengujian tidak memakai SQLite asli. `NoteRepository` diganti fake di `test/support/fake_note_repository.dart`. Sebelumnya fake ini menumpang di satu file test; sekarang dipakai bersama oleh unit test dan widget test.

Fake bisa mengatur daftar catatan, melempar exception lewat `throwError`, mengembalikan `Failure` saat simpan lewat `failWrites`, dan menolak penandaan bersih lewat `failSyncIds`. Dengan begitu skenario gagal seperti `database penuh` atau `db locked` bisa dipicu kapan saja tanpa merusak database perangkat.

Widget test memakai `ProviderScope` yang meng-override `noteRepositoryProvider` ke fake. Halaman detail diuji di dalam `GoRouter` kecil supaya `pop()` setelah simpan punya tujuan. Satu hal yang sempat bikin test menggantung: Riverpod 3 mencoba ulang provider yang gagal, jadi untuk test error saya pasang `retry: (_, _) => null` agar `pumpAndSettle` tidak menunggu timer.

Pengujian integrasi ada di `integration_test/app_test.dart`. Ia menjalankan `main()` sungguhan, menekan `Tambah`, mengisi judul unik, menekan `Simpan`, memastikan catatan tampil, lalu menghapusnya lagi lewat tombol hapus di barisnya. Test ini memakai `pump` manual, bukan `pumpAndSettle`, karena bagian posts menampilkan indikator loading dan memanggil jaringan. Percobaan pertama sempat gagal di pemeriksaan `find.text('Catatan baru')` karena dialog masih dalam animasi menutup; solusinya menunggu dialog hilang dulu sebelum memeriksa.

---

### Hasil

`flutter test` menjalankan **56 test** dan semuanya lulus, terdiri dari 45 test minggu 11 ditambah 11 widget test baru di `test/notes_page_test.dart` (6) dan `test/note_detail_test.dart` (5).

`flutter test integration_test/app_test.dart -d emulator-5554` lulus di emulator Pixel_9 (Android 16). `flutter analyze` selesai tanpa temuan, dan `dart format --output=none --set-exit-if-changed lib test integration_test` melaporkan 0 berkas berubah.

Untuk melihat perilakunya langsung, saya jalankan build debug minggu 12 di emulator lalu membuat satu catatan lewat UI:

![Daftar catatan berisi satu catatan baru dengan badge belum tersinkron](screenshots/01-daftar-catatan.png)

Dialog tambah catatan yang dipakai widget test:

![Dialog Catatan baru dengan kolom judul kosong](screenshots/02-dialog-tambah-catatan.png)

Kalau judul dibiarkan kosong lalu `Simpan` ditekan, pesan dari domain muncul di bawah dan daftar tidak bertambah:

![SnackBar Judul catatan tidak boleh kosong di bawah daftar](screenshots/03-validasi-judul-kosong.png)

Hasil `flutter test --coverage -r compact` dan `flutter analyze` di terminal:

![Terminal menampilkan 56 test lulus dan analyze tanpa temuan](screenshots/04-hasil-test-dan-analisis.png)

Cakupan dari `flutter test --coverage` adalah **58,1%** (275 dari 473 baris) pada 23 berkas yang dimuat test. Rinciannya:

| Bagian | Baris tercakup | Persentase |
| --- | --- | --- |
| Domain notes dan assistant | 100%, kecuali `sync_notes` (9/10) | 90–100% |
| `notes_list.dart`, `note_tile.dart` | 17/17, 24/25 | 96–100% |
| `notes_page.dart`, `note_detail_page.dart` | 56/81, 45/53 | 69–85% |
| `note_repository_impl.dart`, `db.dart` | 0/55, 0/7 | 0% |

`notes_page.dart` belum 100% karena beberapa aksi (buka detail, hapus dari daftar, sync lewat app bar) hanya terjalankan di integration test, bukan di widget test.

---

### Yang belum terselesaikan

- `note_repository_impl.dart` (55 baris) dan `db.dart` (7 baris) belum terukur di cakupan unit karena memakai plugin `sqflite`. Keduanya baru dijalankan oleh integration test di perangkat, dan `flutter test --coverage` tidak menghitung pengujian integrasi.
- Fitur posts, preferences, router, dan `main.dart` tidak dimuat oleh unit atau widget test, jadi tidak muncul sama sekali di laporan cakupan.
- `assistant_providers.dart` baru 15% dan `ai_repository_impl.dart` 33%. Sisanya butuh `flutter_secure_storage` dan HTTP nyata ke Gemini, dan belum diuji dengan nilai tiruan.
- Integration test bergantung pada data perangkat. Catatan uji dihapus di akhir test, tetapi kalau test gagal di tengah, catatan `Uji integrasi ...` tertinggal di database emulator; satu catatan seperti itu memang masih ada di emulator dari percobaan yang gagal. Test ini juga tidak dijalankan di CI karena CI tidak menyediakan emulator.

---

### Refleksi

**Bug apa yang paling mungkin terlewat tanpa pengujian yang ditulis?**

Yang paling rawan menurut saya adalah sambungan antara widget, provider, dan repository. Unit test bisa tetap hijau walaupun dialog tambah tidak meneruskan judul yang diketik, SnackBar menampilkan pesan yang salah, atau halaman detail tidak menutup setelah simpan. Widget test baru menangkap hal seperti itu karena ia memeriksa teks dan keadaan layar setelah tombol ditekan. Tanpa integration test, masalah wiring antara `main()`, provider, dan SQLite di perangkat juga tidak akan terlihat.

**Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?**

`NoteRepository` perlu fake karena implementasi aslinya bergantung pada SQLite perangkat. Dengan fake, test jalan di VM biasa dalam beberapa detik, datanya tidak tercampur antar test, dan kegagalan yang sulit dibuat dengan database asli (misalnya `database penuh`) bisa dipicu dengan mudah. Router juga diganti router kecil di widget test supaya navigasi hanya berisi halaman yang sedang diuji.

**Apa perbedaan nilai pengujian widget dan pengujian integrasi pada fitur ini?**

Widget test cepat dan pas untuk memeriksa satu layar: validasi judul, pesan error, dan perubahan daftar setelah aksi. Integration test memeriksa rangkaian nyatanya, dari `main()` sampai SQLite lalu kembali ke layar, termasuk hal yang tidak terlihat oleh widget test seperti plugin database, build aplikasi, dan navigasi antarhalaman. Biayanya lebih besar karena butuh emulator dan APK, jadi cukup satu alur utama saja.


