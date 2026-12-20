# Laporan Rilis Beta — 0.3.0+3

## Kandidat

| Item | Nilai |
| --- | --- |
| Versi | `0.3.0+3` |
| Commit | `d042150` (branch `feat/week-14-deployment`) |
| Package | `com.example.mobile_week_14` |
| Build CI | https://github.com/kmilaz/244107020111-mobile-course/actions/runs/50642393752 (job `release`, 7 menit 17 detik) |
| Artefak | `android-builds-14-week-14-deployment-monitoring` (72.681.085 byte), `android-symbols-14-week-14-deployment-monitoring` (5.512.846 byte) |
| APK release | `app-release.apk`, 50.916.019 byte, SHA-256 `0ab5977c0d582a661abfc5fd19c641d714fe875aa024bba086523af480a41c30` |
| AAB release | `app-release.aab`, 49.588.897 byte, SHA-256 `eeba9994fec29c700b8333844063480690d0a2d0b776b025cbd15960a4b30a92` |

APK dan AAB dibangun dengan `--obfuscate --split-debug-info` terpisah; simbolnya diunggah sebagai artefak terpisah.

## Pemeriksaan

- `flutter analyze --fatal-infos`: tanpa temuan.
- `dart format --output=none --set-exit-if-changed lib test integration_test`: 65 berkas, 0 berubah.
- `flutter test`: 149 test lulus (145 dari minggu 13 ditambah 3 test `telemetry` dan 1 test tombol masukan beta).
- CI `verify (14-week-14-deployment-monitoring)` lulus sekitar 1 menit 22 detik; job lain di `ci.yml` tetap lulus (integrasi minggu 12 sekitar 6 menit).

## Distribusi beta: alternatif yang dipakai

Google Play Console dan Firebase App Distribution tidak tersedia di lingkungan ini (tidak ada akun atau kredensial). Sebagai alternatif yang benar-benar dijalankan:

1. Mengunduh artefak `android-builds-14-week-14-deployment-monitoring` dari run CI di atas.
2. Memasang `app-release.apk` ke emulator Pixel_9 (Android 16) dengan `adb install -r`.
3. Menjalankan aplikasi release, membuka layar Pengaturan, menekan `Kirim masukan beta`, lalu kembali dan menambah catatan `Catatan beta RC3`.

Bukti:

- `screenshots/01-kirim-masukan-beta.png` — snackbar konfirmasi setelah menekan tombol masukan beta di build release.
- `screenshots/02-alur-utama-release.png` — catatan baru `Catatan beta RC3` tampil di daftar dengan chip `1 belum sync`.

Keterbatasan: tidak ada pengguna lain atau perangkat fisik, dan tidak ada tautan opt-in Play Console. Distribusi hanya diuji pada satu emulator.

## Telemetry: alternatif yang dipakai

Firebase Crashlytics/Analytics juga membutuhkan project Firebase dan `google-services.json` yang tidak tersedia. Sebagai gantinya, minggu ini menambahkan `lib/core/telemetry.dart`:

- `Telemetry().event(...)` mencatat satu baris terstruktur ke log perangkat. Hanya parameter daftar putih `screen_name` yang diterima; parameter lain seperti email atau token dibuang.
- `Telemetry().error(...)` hanya mencatat tipe error dan versi aplikasi; pesan dan stack trace tidak ditulis agar isi catatan pengguna tidak bocor.
- `Telemetry.installErrorHandlers()` dipanggil di `main()` untuk `FlutterError.onError` dan `PlatformDispatcher.instance.onError`, tanpa menelan handler sebelumnya.

Verifikasi:

- Event: `adb logcat -d` setelah menekan tombol masukan beta pada APK release menghasilkan baris di `docs/telemetry-sample.log`:
  `I flutter : [TELEMETRY] event=beta_feedback_sent screen_name=settings app=0.3.0+3`
- Error: `test/telemetry_test.dart` memverifikasi hanya tipe error yang tercatat, pesan/stack tidak ikut, dan handler sebelumnya tetap dipanggil.

Keterbatasan: log hanya ada di perangkat/logcat, tidak ada dashboard, tidak ada agregasi crash-free rate, dan tidak ada laporan otomatis ke layanan luar.

## Temuan dan dampak

- Alur utama (tambah catatan) berjalan di build release tanpa crash.
- Bagian posts menampilkan `dari cache - gagal refresh` karena permintaan jaringan di emulator gagal. Ini tidak memengaruhi catatan lokal dan sudah tertangani sebagai kegagalan jaringan.
- Tidak ada data pribadi pada log: event hanya memuat `screen_name=settings` dan versi aplikasi.

## Keputusan

Lanjutkan ke pengujian beta terbatas (internal) untuk alur catatan lokal. Belum layak diperluas sebelum keystore rilis nyata dipasang, Firebase/Crashlytics terhubung, dan tombol/tautan distribusi resmi tersedia.

## Langkah berikutnya

1. Buat project Firebase, tambahkan `google-services.json` lewat langkah rilis yang aman (tidak di-commit bila memuat kredensial sensitif), lalu verifikasi event dan crash di dashboard.
2. Siapkan keystore rilis di luar repo dan pasang lewat GitHub Actions Secrets.
3. Daftarkan AAB ke track internalPlay Console saat akses tersedia, lalu ulangi alur uji yang sama.

## Penggunaan AI

Tidak ada analisis log yang dibantu AI pada minggu ini; seluruh keluaran log diperiksa langsung dari `adb logcat` dan test.
