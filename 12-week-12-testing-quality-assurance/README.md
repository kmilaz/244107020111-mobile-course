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

### Cara pengujian

Sebagian besar perilaku diuji tanpa perangkat. Sumber data yang dipakai masing-masing:

- **Repository catatan:** widget test memakai `FakeNoteRepository` di `test/support/fake_note_repository.dart`, yang bisa mengatur daftar catatan, melempar `throwError`, mengembalikan `Failure` saat simpan lewat `failWrites`, dan menolak penandaan bersih lewat `failSyncIds`. Implementasi SQLite aslinya diuji terpisah di `test/note_repository_ffi_test.dart` dengan `sqflite_common_ffi`, jadi database sungguhan jalan di VM.
- **Cache posts:** `PostsCacheImpl` diuji dengan SQLite FFI di `test/posts_cache_ffi_test.dart`, sedangkan `PostRepositoryImpl` diuji dengan adapter Dio palsu di `test/posts_test.dart`, termasuk status 500 dan timeout.
- **Asisten AI:** `AiRepositoryImpl` memakai adapter Dio palsu dan `TestFlutterSecureStoragePlatform` untuk menguji 401, 429, 503, balasan rusak, dan kunci tersimpan. `QuotaStoreImpl` memakai `SharedPreferences.setMockInitialValues`.
- **Preferences dan router:** halaman pengaturan diuji dengan repository palsu; `test/router_test.dart` menjalankan `MainApp` dengan provider di-override untuk memeriksa rute daftar, detail, asisten, dan pengaturan.

Widget test memakai `ProviderScope` dengan override provider terkait. Halaman detail diuji di dalam `GoRouter` kecil supaya `pop()` setelah simpan punya tujuan. Satu hal yang sempat bikin test menggantung: Riverpod 3 mencoba ulang provider yang gagal, jadi untuk test error saya pasang `retry: (_, _) => null` agar `pumpAndSettle` tidak menunggu timer.

Pengujian integrasi ada di `integration_test/app_test.dart`. Ia menjalankan `main()` sungguhan, menekan `Tambah`, mengisi judul unik, menekan `Simpan`, memastikan catatan tampil, lalu menghapusnya lagi lewat tombol hapus di barisnya. Test ini memakai `pump` manual, bukan `pumpAndSettle`, karena bagian posts menampilkan indikator loading dan memanggil jaringan. Percobaan pertama sempat gagal di pemeriksaan `find.text('Catatan baru')` karena dialog masih dalam animasi menutup; solusinya menunggu dialog hilang dulu sebelum memeriksa.

---

### Hasil

`flutter test` menjalankan **118 test** dan semuanya lulus. Selain 45 test minggu 11, ada 11 widget test untuk dialog tambah dan halaman detail, 9 test repository di SQLite FFI, 5 test cache posts, 15 test posts, 8 test preferences, 11 test asisten, 9 test halaman asisten, dan 4 test router.

`flutter test integration_test/app_test.dart -d emulator-5554` lulus di emulator Pixel_9 (Android 16). `flutter analyze` selesai tanpa temuan, dan `dart format --output=none --set-exit-if-changed lib test integration_test` melaporkan 0 berkas berubah.

Untuk melihat perilakunya langsung, saya jalankan build debug minggu 12 di emulator lalu membuat satu catatan lewat UI:

![Daftar catatan berisi satu catatan baru dengan badge belum tersinkron](screenshots/01-daftar-catatan.png)

Dialog tambah catatan yang dipakai widget test:

![Dialog Catatan baru dengan kolom judul kosong](screenshots/02-dialog-tambah-catatan.png)

Kalau judul dibiarkan kosong lalu `Simpan` ditekan, pesan dari domain muncul di bawah dan daftar tidak bertambah:

![SnackBar Judul catatan tidak boleh kosong di bawah daftar](screenshots/03-validasi-judul-kosong.png)

Hasil `flutter test --coverage -r compact` dan `flutter analyze` di terminal:

![Terminal menampilkan 118 test lulus dan analyze tanpa temuan](screenshots/04-hasil-test-dan-analisis.png)

Cakupan dari `flutter test --coverage` adalah **89,0%** (729 dari 819 baris) pada 38 berkas yang dimuat test. Rinciannya:

| Bagian | Contoh | Baris tercakup |
| --- | --- | --- |
| Domain | `assistant_rules`, `note_title`, `add_note`, `load_posts_cache_first` | 90–100% |
| Lapisan data | `note_repository_impl` 55/55, `db` 7/7, `posts_cache_impl` 27/27, `ai_repository_impl` 46/48, `quota_store_impl` 10/10, `preferences_repository_impl` 14/17 | 82–100% |
| Halaman dan widget | `settings_page` 14/14, `posts_section` 35/35, `assistant_page` 101/104, `notes_page` 62/81, `note_detail_page` 45/53 | 77–100% |
| Router dan `main.dart` | `router` 10/10, `main` 14/18 | 78–100% |
| `perf_probe.dart` | 0/35 | 0% |

`notes_page.dart` masih 77% karena aksi buka detail, hapus, dan sync lewat app bar baru dijalankan router test atau integration test, bukan diperiksa hasilnya lewat widget test.

---

### Yang belum terselesaikan

- `perf_probe.dart` (35 baris) belum terukur karena hanya aktif di build profile/release; pengukurannya dilakukan manual di minggu 11.
- Beberapa cabang error langka belum terpicu mock: `notes_page.dart` 77%, `note_detail_page.dart` 85%, `main.dart` 78%, dan `preferences_repository_impl.dart` 82% (misalnya SharedPreferences gagal menulis).
- Integration test hanya jalan manual di emulator, tidak di CI; bila gagal di tengah, catatan `Uji integrasi ...` tertinggal di database perangkat.

---

### Refleksi

**Bug apa yang paling mungkin terlewat tanpa pengujian yang ditulis?**

Yang paling rawan menurut saya adalah sambungan antara widget, provider, dan repository. Unit test bisa tetap hijau walaupun dialog tambah tidak meneruskan judul yang diketik, SnackBar menampilkan pesan yang salah, atau halaman detail tidak menutup setelah simpan. Widget test baru menangkap hal seperti itu karena ia memeriksa teks dan keadaan layar setelah tombol ditekan. Tanpa integration test, masalah wiring antara `main()`, provider, dan SQLite di perangkat juga tidak akan terlihat.

**Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?**

`NoteRepository` perlu fake untuk widget test karena layar harus bisa memicu `database penuh` atau `db locked` kapan saja tanpa menyentuh database perangkat; lapisan datanya sendiri diuji dengan SQLite asli lewat `sqflite_common_ffi`. Yang tetap perlu diganti di unit test adalah HTTP (adapter Dio palsu untuk Gemini dan posts), secure storage (platform uji), dan SharedPreferences tiruan, sehingga jawaban 401, 429, 503, atau balasan rusak bisa diulang tanpa jaringan. Router juga diganti router kecil di widget test supaya navigasi hanya berisi halaman yang sedang diuji.

**Apa perbedaan nilai pengujian widget dan pengujian integrasi pada fitur ini?**

Widget test cepat dan pas untuk memeriksa satu layar: validasi judul, pesan error, dan perubahan daftar setelah aksi. Integration test memeriksa rangkaian nyatanya, dari `main()` sampai SQLite lalu kembali ke layar, termasuk hal yang tidak terlihat oleh widget test seperti plugin database, build aplikasi, dan navigasi antarhalaman. Biayanya lebih besar karena butuh emulator dan APK, jadi cukup satu alur utama saja.


