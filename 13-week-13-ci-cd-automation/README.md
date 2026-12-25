# Minggu 13 — CI/CD dan Otomatisasi

### Tujuan

Mini project ini dibuat untuk memahami alur CI/CD aplikasi Flutter memakai GitHub Actions. Secara spesifik, project ini bertujuan membuat workflow yang menjalankan pemeriksaan format, analisis statis, dan pengujian secara otomatis; membangun APK dan Android App Bundle (AAB) release lalu menyimpannya sebagai artefak; serta memahami versioning, batas penyimpanan secrets, dan risiko keamanan pada pipeline rilis.

---

### Fitur Utama

Aplikasi ini adalah aplikasi catatan offline (Offline Notes) yang tetap bisa dibaca dan ditulis tanpa internet, lalu disinkronkan saat online. Fitur aplikasinya:

- CRUD catatan yang persisten dengan SQLite (sqflite), daftar diurutkan `updated_at` terbaru, dan pencarian judul
- Badge "belum tersinkron" per catatan dan chip ringkasan antrean sync di AppBar
- Antrean sinkronisasi: setiap catatan ditandai bersih satu per satu setelah diterima server
- Halaman detail catatan (`/note/:id`) untuk mengubah dan menghapus
- Cache-first read untuk posts (`GET /posts`) dengan toggle **Force offline** dan label sumber data
- Asisten AI untuk bertanya tentang catatan: API key Gemini di secure storage, kuota 20 pertanyaan per hari, penolakan NIK/telepon/email, serta tombol coba lagi untuk kegagalan jaringan
- Preferensi tema gelap/terang dan waktu terakhir dibuka (SharedPreferences)

Di minggu ini (`package: mobile_week_13`, versi `0.2.0+2`) aplikasi dilengkapi pipeline CI/CD: workflow `.github/workflows/android-release.yml` untuk format, `flutter analyze --fatal-infos`, `flutter test`, build APK dan AAB release dengan obfuscation, unggah artefak build dan simbol, pemicu `workflow_dispatch` per folder, serta keikutsertaan folder 13 di matriks `verify`.

---

### Stack Teknologi

- Flutter 3.47.2 (Dart 3.13.2)
- GitHub Actions (`actions/checkout@v4`, `actions/setup-java@v4`, `subosito/flutter-action@v2`, `actions/upload-artifact@v4`)
- Java 17 (Temurin) dan Android Gradle
- `flutter test`, `dart format`, `flutter analyze`

---

### Cara Menjalankan

Workflow dijalankan otomatis saat pull request atau push ke folder minggu 13, atau manual:

```bash
gh workflow run android-release.yml \
  -f folder=13-week-13-ci-cd-automation
```

Pemeriksaan yang sama dapat dijalankan lokal di folder ini:

```bash
cd 13-week-13-ci-cd-automation
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols-apk
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols-aab
```

---

### Hasil yang Dicapai

#### Praktikum 1 — Workflow CI Flutter

Workflow `android-release.yml` dibuat terpisah dari workflow `ci.yml` supaya build rilis tidak memperlambat pemeriksaan unit test folder lain. Setiap job memakai permission minimum `contents: read`, memakai `concurrency` agar run lama untuk ref yang sama dibatalkan, dan memasang Java 17 serta Flutter 3.47.2 sebelum menjalankan langkah berikut:

1. `flutter pub get`
2. `dart format --output=none --set-exit-if-changed lib test integration_test`
3. `flutter analyze --fatal-infos`
4. `flutter test`

Langkah format dan analisis dibuat gagal bila ada temuan, sehingga masalah seperti import tidak terpakai atau format yang melenceng berhenti sebelum merge. Folder 13 juga ditambahkan ke matriks `verify` di `ci.yml`; job `verify (13-week-13-ci-cd-automation)` lulus sekitar 1 menit 20 detik di run PR.

#### Praktikum 2 — Build dan Unggah APK/AAB

Setelah pemeriksaan lulus, workflow menjalankan dua build release:

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols-apk
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols-aab
```

Kedua artefak diunggah dengan `actions/upload-artifact@v4`; `if-no-files-found: error` membuat job gagal bila file tidak terbentuk. Simbol obfuscation diunggah sebagai artefak terpisah agar stack trace release masih bisa dibaca, dan kedua artefak disimpan 7 hari.

Hasil run `android-release` pada PR #27 untuk commit `1609c32`: https://github.com/kmilaz/244107020111-mobile-course/actions/runs/50640893096 (6 menit 49 detik). Artefak yang terbentuk: `android-builds-13-week-13-ci-cd-automation` (72.675.218 byte) dan `android-symbols-13-week-13-ci-cd-automation` (5.510.036 byte).

Pemeriksaan lokal sebelum push juga lulus: format 63 berkas tanpa perubahan, `flutter analyze --fatal-infos` tanpa temuan, `flutter test` 145 lulus, build AAB 47,3 MB, dan build APK 48,5 MB.

#### Praktikum 3 — Versi, Secrets, dan Keamanan

Versi aplikasi dinaikkan menjadi `0.2.0+2` (0.2.0 untuk fitur CI/CD, build number 2). Kandidat berikutnya untuk minggu 14 adalah `0.3.0+3`; build number harus naik di setiap unggahan. Commit rilis ini ditandai tag `v0.2.0`.

Aturan secrets yang diterapkan: keystore rilis tidak boleh masuk repository dan harus dipasang lewat GitHub Actions Secrets; nilai `--dart-define` bukan rahasia karena ikut terkompilasi ke aplikasi; pull request dari fork tidak mendapat akses secrets; simbol obfuscation tidak boleh dibagikan publik karena membantu membaca kode release.

Risiko yang masih perlu ditangani: release build masih memakai debug keystore dari template, simbol obfuscation tersimpan sebagai artefak CI selama 7 hari, belum ada certificate pinning, dan dependency belum diperbarui otomatis maupun dipindai kerentanannya.

---

### Refleksi

1. Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?
> Format yang melenceng, peringatan analyzer (seperti import tidak terpakai), dan regresi perilaku lewat 145 test. Job build release juga menangkap konfigurasi Gradle atau signing yang rusak sebelum artefak diedarkan. Saat job integration di `develop` gagal karena Maven Central mengembalikan 429, log langsung menunjukkan error unduhan Gradle, bukan bug kode.

2. Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?
> Nama workflow, job, dan step yang gagal; log step berisi pesan Gradle/Flutter dan exit code; commit SHA beserta tautan run; serta daftar artefak yang seharusnya terbentuk. Secret tidak pernah ditampilkan di log, jadi tidak perlu dicari di sana.

3. Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?
> Konfigurasi keystore dan signing release, pemilihan nilai `--dart-define` produksi, perubahan pada `android-release.yml` karena memengaruhi artefak yang diunggah, serta keputusan rollout ke track distribusi.
