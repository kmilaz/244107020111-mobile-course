# Security Review — Minggu 15

## Ruang lingkup dan metode

Review statis pada `android/app/src/main/AndroidManifest.xml`, `res/xml/data_extraction_rules.xml`, `lib/core/telemetry.dart`, `lib/features/assistant/`, `lib/features/preferences/`, dan `pubspec.yaml`. Review dinamis pada `app-release.apk` hasil CI (commit `256476f`, run https://github.com/kmilaz/244107020111-mobile-course/actions/runs/50645663826): dump manifest dengan `aapt2`, pasang dan jalankan di emulator Pixel_9 (Android 16), serta `adb logcat`. Pemeriksaan otomatis: `flutter test`, `flutter analyze --fatal-infos`, `flutter build apk/appbundle --release --obfuscate --split-debug-info`.

## Temuan dan status

| ID | Temuan | Kategori OWASP | Severity | Status |
| --- | --- | --- | --- | --- |
| SEC-001 | Backup cloud dan transfer perangkat tidak dibatasi; database dan prefs dapat ikut tersalin | M8 Security Misconfiguration / M9 Insecure Data Storage | Tinggi | Mitigated |
| SEC-002 | `AiRepositoryImpl` mencetak isi respons error AI (hingga 400 karakter) ke `debugPrint` saat mode debug | M1/M9 (kebocoran log) | Sedang | Mitigated |
| SEC-003 | `usesCleartextTraffic` tidak dinyatakan eksplisit, hanya bergantung default target SDK | M8 Security Misconfiguration | Rendah | Mitigated |

### SEC-001 — Backup dan transfer data

- **Sebelum:** dump manifest pada `app-release.apk` minggu 14 (run 50642393752) tidak memuat `allowBackup`, `fullBackupContent`, maupun `dataExtractionRules`; secara default Android mengizinkan backup cloud.
- **Perbaikan:** `AndroidManifest.xml` menyetel `android:allowBackup="false"`, `android:fullBackupContent="false"`, dan `android:dataExtractionRules="@xml/data_extraction_rules"`. Berkas aturan mengecualikan domain `root`, `file`, `database`, `sharedpref`, dan `external` untuk `<cloud-backup>` dan `<device-transfer>`.
- **Bukti sesudah:** dump manifest `app-release.apk` minggu 15 (run 50645663826):
  ```text
  android:allowBackup(0x01010280)=false
  android:fullBackupContent(0x010104eb)=false
  android:dataExtractionRules(0x0101063e)=@0x7f100000
  ```
- **Verifikasi:** `test/security_config_test.dart` — `backup dan transfer data dimatikan`, `semua domain dikecualikan dari backup cloud`, `semua domain dikecualikan dari transfer perangkat` (lulus).

### SEC-002 — Redaksi log error AI

- **Sebelum:** pada `lib/features/assistant/data/repositories/ai_repository_impl.dart` minggu 14, blok `if (kDebugMode)` mencetak `'AI body: ' + body.toString().substring(0, 400)`; isi respons layanan dapat memantulkan teks pengguna ke log.
- **Perbaikan:** hanya `AI error: <jenis> status <kode>` yang dicatat; isi respons tidak dibaca.
- **Verifikasi:** `test/ai_repository_test.dart` — `isi respons error tidak ikut dicatat di log` memakai respons 401 berisi `rahasia-pengguna-123`, memastikan log memuat status 401 tetapi tidak memuat isi tersebut dan tidak ada baris `AI body:`. Test `API key hanya ditulis ke secure storage, bukan SharedPreferences` juga memastikan key tidak bocor ke preferensi.

### SEC-003 — Cleartext HTTP eksplisit ditolak

- **Sebelum:** tidak ada atribut `usesCleartextTraffic`; perilaku bergantung default target SDK.
- **Perbaikan:** `android:usesCleartextTraffic="false"` ditambahkan di manifest.
- **Bukti sesudah:** dump manifest minggu 15 memuat `android:usesCleartextTraffic(0x010104ec)=false`.
- **Verifikasi:** `test/security_config_test.dart` — `cleartext HTTP ditolak` (lulus).

## Pemeriksaan dan uji negatif lain

- `flutter test`: **156 test lulus** (termasuk 5 test konfigurasi keamanan dan 2 test AI baru).
- `flutter analyze --fatal-infos`: tanpa temuan; format 66 berkas tidak berubah.
- Uji negatif domain yang sudah ada tetap lulus: `normalizeQuestion` menolak NIK, nomor telepon, email, pertanyaan kosong, dan terlalu panjang; `Telemetry` membuang parameter selain `screen_name` dan tidak mencetak pesan/stack trace.
- Aplikasi release minggu 15 dipasang di emulator Pixel_9 dan terbuka normal setelah hardening (lihat `screenshots/01-aplikasi-setelah-hardening.png`); bukti test keamanan ada di `screenshots/02-test-keamanan-lulus.png`.

## Artefak

- APK release: 50.916.735 byte, SHA-256 `4ddd94f795efe9adab2bd3cb1489833cbcac87795a4401ffcc95c5b626c5b56b`
- AAB release: 49.589.698 byte, SHA-256 `f67bc7841bf100516a9222020fa1c8901b3832154656703d2c37b93ddf5bd816`
- Build memakai `--obfuscate --split-debug-info` terpisah untuk APK dan AAB; simbol diunggah sebagai artefak CI terpisah.

## Batasan review

Tidak ada perangkat fisik, perangkat root, atau instrumentasi dinamis (Frida/proxy intersepsi). Tidak ada pemindaian CVE dependensi otomatis; `pubspec.lock` hanya mengunci versi. Keystore rilis masih debug key sehingga artefak belum boleh diunggah publik. Tidak ada hasil AI yang dipakai dalam review ini; seluruh temuan diverifikasi manual dari kode, dump manifest, dan test.
