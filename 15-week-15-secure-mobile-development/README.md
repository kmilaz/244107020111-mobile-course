# Minggu 15 — Secure Mobile Development

### Tujuan

Mini project ini dibuat untuk memahami keamanan aplikasi mobile sebagai bagian dari proses rekayasa, bukan pemeriksaan tambahan menjelang rilis. Secara spesifik, project ini bertujuan memetakan risiko aplikasi terhadap OWASP Mobile Top 10 (2024), menjaga kredensial dan data sensitif tanpa menanamkannya di kode sumber atau riwayat Git, menerapkan hardening pada konfigurasi build dan Android, menguji perbaikan dengan skenario negatif, serta mendokumentasikan risiko sisa beserta alasan penerimaannya.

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

Di minggu ini (`package: mobile_week_15`, versi `0.3.1+4`) aplikasi di-hardening: backup cloud dan transfer data Android dimatikan, cleartext HTTP ditolak eksplisit, dan isi respons error layanan AI tidak lagi dicetak ke log. Dokumentasi keamanannya ada di `docs/threat-model.md`, `docs/security-review.md`, dan `docs/risk-register.md`.

---

### Stack Teknologi

- Flutter 3.47.2 (Dart 3.13.2)
- `flutter_secure_storage` untuk API key Gemini
- `shared_preferences`, `sqflite`, `dio`, `flutter_riverpod`, `go_router`
- Android SDK `aapt2` untuk memeriksa manifest APK release
- ADB dan emulator Pixel_9 (Android 16)
- `flutter_test` (156 test)

---

### Cara Menjalankan

```bash
cd 15-week-15-secure-mobile-development
flutter pub get
flutter analyze --fatal-infos
flutter test
```

Pemeriksaan manifest pada APK release:

```bash
aapt2 dump xmltree --file AndroidManifest.xml \
  build/app/outputs/flutter-apk/app-release.apk | grep -E \
  "allowBackup|fullBackupContent|usesCleartextTraffic|dataExtractionRules"
```

Build release dan artefak CI:

```bash
gh workflow run android-release.yml \
  -f folder=15-week-15-secure-mobile-development
```

---

### Hasil yang Dicapai

#### Praktikum 1 — Threat Model dan Risk Register

`docs/threat-model.md` memuat aset (isi catatan di SQLite, API key Gemini di secure storage, pertanyaan ke AI, preferensi non-sensitif, artefak rilis), ancaman, kontrol, dan risiko sisa yang dipetakan ke OWASP Mobile Top 10 2024. `docs/risk-register.md` mencatat keputusan risiko: database plaintext diterima karena perangkat target tidak di-root dan backup sudah dimatikan; certificate pinning ditunda karena endpoint memakai TLS dengan CA sistem; keystore debug ditandai sebagai penghalang sebelum unggah publik.

#### Praktikum 2 — Hardening Konfigurasi Android (SEC-001, SEC-003)

`AndroidManifest.xml` sebelumnya tidak memuat atribut backup maupun `usesCleartextTraffic`, sehingga perilaku bergantung default platform. Perbaikan yang diterapkan:

```xml
<application
    android:label="mobile_week_15"
    android:allowBackup="false"
    android:fullBackupContent="false"
    android:dataExtractionRules="@xml/data_extraction_rules"
    android:usesCleartextTraffic="false">
```

Berkas `android/app/src/main/res/xml/data_extraction_rules.xml` mengecualikan domain `root`, `file`, `database`, `sharedpref`, dan `external` pada `<cloud-backup>` dan `<device-transfer>`.

Bukti sebelum/sesudah diambil dengan `aapt2 dump xmltree` pada APK release. APK minggu 14 (run 50642393752) tidak memuat atribut tersebut; APK minggu 15 (run 50645663826) memuat:

```text
android:allowBackup(0x01010280)=false
android:fullBackupContent(0x010104eb)=false
android:usesCleartextTraffic(0x010104ec)=false
android:dataExtractionRules(0x0101063e)=@0x7f100000
```

Verifikasi otomatis ada di `test/security_config_test.dart`: backup dan transfer dimatikan, cleartext ditolak, semua domain dikecualikan, dan hanya satu activity yang diekspor.

#### Praktikum 3 — Redaksi Log dan Kredensial (SEC-002)

Di minggu 14, `AiRepositoryImpl` masih mencetak `AI body: ...` (sampai 400 karakter) saat mode debug, sehingga isi respons layanan berpotensi memantulkan data pengguna ke log. Blok pencetakan body dihapus; sekarang hanya baris `AI error: <jenis> status <kode>` yang dicatat.

Test regresi `isi respons error tidak ikut dicatat di log` di `test/ai_repository_test.dart` memakai respons 401 berisi `rahasia-pengguna-123`, lalu memastikan log memuat status 401 tetapi tidak memuat isi tersebut. Test `API key hanya ditulis ke secure storage, bukan SharedPreferences` memastikan API key tidak muncul di preferensi.

#### Verifikasi dan Bukti

- `flutter test`: 156 test lulus; `flutter analyze --fatal-infos`: tanpa temuan; format 66 berkas tidak berubah.
- Uji negatif domain yang sudah ada tetap lulus: `normalizeQuestion` menolak NIK, nomor telepon, email, pertanyaan kosong, dan pertanyaan terlalu panjang; `Telemetry` membuang parameter selain `screen_name` dan tidak mencetak pesan atau stack trace.
- APK release minggu 15 (run https://github.com/kmilaz/244107020111-mobile-course/actions/runs/50645663826, commit `256476f`) memiliki SHA-256 `4ddd94f795efe9adab2bd3cb1489833cbcac87795a4401ffcc95c5b626c5b56b`; AAB SHA-256 `f67bc7841bf100516a9222020fa1c8901b3832154656703d2c37b93ddf5bd816`. Aplikasi dipasang di emulator Pixel_9 dan terbuka normal setelah hardening.

![Aplikasi release minggu 15 setelah hardening](screenshots/01-aplikasi-setelah-hardening.png)
![Hasil test keamanan dan analyze](screenshots/02-test-keamanan-lulus.png)

Batasan review: tidak ada perangkat fisik, perangkat root, atau instrumentasi dinamis; tidak ada pemindaian CVE dependensi otomatis; release build masih memakai debug keystore. Tidak ada hasil AI yang dipakai dalam review ini; semua temuan diverifikasi manual dari kode, dump manifest, logcat, dan test.

---

### Refleksi

1. Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?
> Kebocoran API key Gemini dan isi catatan. API key bisa dipakai orang lain untuk membebani kuota dan biaya, sedangkan catatan adalah data pribadi pengguna. Backup cloud yang terbuka juga berisiko menyalin database dan preferensi tanpa sepengetahuan pengguna, jadi itu yang diprioritaskan lebih dulu.

2. Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?
> Kontrol backup bawaan Android belum ada, `usesCleartextTraffic` hanya mengandalkan default, dan log debug AI sempat memuat isi respons. Prioritas disusun dari dampak dan kemudahan verifikasi: backup (dampak tinggi, perbaikan konfigurasi), redaksi log (sedang, perubahan kode kecil), lalu cleartext eksplisit (rendah). Enkripsi database dan certificate pinning ditunda karena menambah kompleksitas dan risiko regresi lebih besar.

3. Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?
> Tidak ada hasil AI yang dipakai pada review ini; seluruh temuan diverifikasi manual dari kode, dump manifest `aapt2`, `adb logcat`, dan test. Bila ada, saran yang tidak cocok dengan kode nyata atau tidak bisa direproduksi akan ditolak.

4. Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?
> Database plaintext diterima karena perangkat target tidak di-root dan backup sudah dimatikan; enkripsi SQLCipher butuh manajemen kunci baru. Tanpa certificate pinning diterima karena endpoint memakai TLS dengan CA sistem dan pinning berisiko mematahkan aplikasi saat rotasi sertifikat. Kuota AI yang dihitung di klien diterima karena hanya pencegah pemakaian tak sengaja. Keystore debug tidak diterima untuk rilis publik dan dicatat sebagai penghalang sebelum unggah.
