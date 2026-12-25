# Minggu 14 — Deployment dan Monitoring

### Tujuan

Mini project ini dibuat untuk memahami alur rilis beta aplikasi Flutter: menyiapkan kandidat rilis dengan versi dan build number yang jelas, membangun AAB, mendistribusikannya ke perangkat uji, lalu mengumpulkan sinyal crash dan penggunaan sebelum memutuskan kelanjutan rilis. Karena tidak ada akun Google Play Console dan project Firebase di lingkungan ini, distribusi dan monitoring dikerjakan dengan alternatif yang benar-benar bisa dijalankan, yaitu pemasangan APK release di emulator dan telemetry log lokal.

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

Di minggu ini (`package: mobile_week_14`, versi `0.3.0+3`) aplikasi disiapkan sebagai kandidat rilis beta: kandidat dibangun CI lewat `android-release.yml`, halaman Pengaturan mendapat tombol **Kirim masukan beta**, dan ditambahkan telemetry lokal `lib/core/telemetry.dart` beserta laporan rilis `docs/release-report.md`.

---

### Stack Teknologi

- Flutter 3.47.2 (Dart 3.13.2)
- GitHub Actions (`android-release.yml` dari minggu 13)
- ADB dan emulator Android (Pixel_9, Android 16)
- `flutter_secure_storage`, `shared_preferences`, `sqflite`, `dio`, `flutter_riverpod`, `go_router`
- `flutter_test` (149 test)

---

### Cara Menjalankan

```bash
cd 14-week-14-deployment-monitoring
flutter pub get
flutter run --release
```

Pemeriksaan dan build:

```bash
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
```

Membangun kandidat beta di CI:

```bash
gh workflow run android-release.yml \
  -f folder=14-week-14-deployment-monitoring
```

Event telemetry dapat dilihat di log perangkat:

```bash
adb logcat | grep TELEMETRY
```

---

### Hasil yang Dicapai

#### Praktikum 1 — Menyiapkan Kandidat Rilis

Versi dinaikkan ke `0.3.0+3` di `pubspec.yaml`. Workflow `android-release.yml` dijalankan manual untuk folder 14 pada commit `d042150` dan lulus dalam 7 menit 17 detik: https://github.com/kmilaz/244107020111-mobile-course/actions/runs/50642393752. Artefak yang dihasilkan: `android-builds-14-week-14-deployment-monitoring` (72.681.085 byte) dan `android-symbols-14-week-14-deployment-monitoring` (5.512.846 byte).

Dari artefak tersebut:

- `app-release.apk`: 50.916.019 byte, SHA-256 `0ab5977c0d582a661abfc5fd19c641d714fe875aa024bba086523af480a41c30`
- `app-release.aab`: 49.588.897 byte, SHA-256 `eeba9994fec29c700b8333844063480690d0a2d0b776b025cbd15960a4b30a92`

Hasil pemeriksaan: `flutter analyze --fatal-infos` tanpa temuan, format 65 berkas tidak berubah, `flutter test` 149 lulus, dan job `verify (14-week-14-deployment-monitoring)` lulus sekitar 1 menit 22 detik di CI.

#### Praktikum 2 — Distribusi Beta

Google Play Console dan Firebase App Distribution tidak tersedia karena tidak ada akun maupun kredensial. Sebagai alternatif, artefak `app-release.apk` diunduh dari run CI, lalu dipasang ke emulator Pixel_9 (Android 16) dengan `adb install -r`, dijalankan, dan diuji alur utamanya: menambah catatan `Catatan beta RC3` lewat tombol Tambah.

![Daftar catatan setelah menambah catatan beta di build release](screenshots/02-alur-utama-release.png)

Keterbatasan: hanya diuji di satu emulator, tanpa perangkat fisik dan tanpa tautan opt-in Play Console.

#### Praktikum 3 — Telemetry dan Analisis Log

Crashlytics dan Analytics membutuhkan project Firebase serta `google-services.json` yang tidak tersedia. Sebagai pengganti, dibuat `lib/core/telemetry.dart`. `Telemetry().event(...)` mencetak satu baris terstruktur; parameter yang diterima hanya `screen_name`, sehingga email atau token yang tidak sengaja dikirim akan dibuang. `Telemetry().error(...)` hanya mencatat tipe error dan versi tanpa pesan atau stack trace supaya isi catatan pengguna tidak bocor. `Telemetry.installErrorHandlers()` membungkus handler global dan tetap memanggil handler sebelumnya.

Tombol **Kirim masukan beta** di Pengaturan menjalankan event `beta_feedback_sent` dan menampilkan SnackBar konfirmasi.

![Layar pengaturan dengan snackbar masukan beta](screenshots/01-kirim-masukan-beta.png)

Pada APK release yang sama, `adb logcat` menghasilkan baris:

```text
12-20 22:25:25.773  5604  5604 I flutter : [TELEMETRY] event=beta_feedback_sent screen_name=settings app=0.3.0+3
```

Baris lengkapnya disimpan di `docs/telemetry-sample.log`. Test `test/telemetry_test.dart` memverifikasi penyaringan parameter, redaksi error, dan penerusan ke handler sebelumnya.

Temuan selama pengujian: alur tambah catatan berjalan tanpa crash di build release, sedangkan bagian posts menampilkan `dari cache - gagal refresh` karena jaringan emulator gagal. Kondisi itu tidak memengaruhi catatan lokal dan sudah ditangani sebagai kegagalan jaringan. Tidak ada data pribadi pada log.

Keputusan rilis: lanjut ke beta internal terbatas untuk alur catatan lokal, tetapi belum diperluas ke publik sebelum keystore rilis nyata dan dashboard Crashlytics tersedia. Rincian ada di `docs/release-report.md`.

---

### Refleksi

1. Bukti apa yang diperlukan sebelum memperluas distribusi beta?
> Alur utama yang lolos di build release pada perangkat nyata, versi dan hash artefak yang tercatat, laporan crash kosong atau sudah ditriase, serta konfirmasi bahwa log hanya memuat data non-sensitif. Saat ini bukti baru ada dari satu emulator dan log lokal, jadi belum cukup untuk memperluas ke pengguna luas.

2. Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?
> Rilis dilanjutkan untuk beta internal terbatas karena tambah catatan berjalan di build release. Perluasan ditahan sampai Crashlytics dan keystore rilis tersedia, karena belum ada cara memantau crash di lapangan.

3. Data apa yang tidak perlu dikirim ke layanan monitoring?
> Isi catatan, API key, email, nomor telepon, dan NIK tidak boleh ikut. Event cukup membawa nama event, nama layar, dan versi aplikasi; error cukup tipe dan versinya.
