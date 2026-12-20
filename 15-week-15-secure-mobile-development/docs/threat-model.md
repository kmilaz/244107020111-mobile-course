# Threat Model — Aplikasi Catatan Offline

## Ruang lingkup dan asumsi

Aplikasi catatan lokal berbasis Flutter dengan asisten AI opsional. Pengguna mengetik catatan di perangkat, data tersimpan di SQLite lokal; API key Gemini disimpan lewat `flutter_secure_storage`. Tidak ada backend sendiri, tidak ada login, dan tidak ada sinkronisasi catatan ke server. Asumsi: perangkat tidak di-root dan OS menerapkan sandbox aplikasi; penyerang dapat mengirim APK berbahaya, mencoba membaca backup, atau melihat log perangkat.

## Aset

| Aset | Lokasi | Mengapa penting |
| --- | --- | --- |
| Isi catatan pengguna | Tabel `notes` di SQLite lokal | Data pribadi; kebocoran merugikan privasi |
| API key Gemini | `flutter_secure_storage` | Kredensial; jika bocor, biaya/quota disalahgunakan |
| Pertanyaan ke AI | Dikirim via HTTPS ke Gemini | Bisa memuat data pribadi bila pengguna salah mengetik |
| Preferensi non-sensitif (tema, waktu buka, kuota) | `SharedPreferences` | Rendah; dipakai untuk tampilan dan pembatas kuota klien |
| Artefak rilis APK/AAB | CI artifact | Integritas aplikasi yang diuji/di-distribusikan |

## Ancaman dan kontrol

| Kategori OWASP Mobile 2024 | Ancaman | Kontrol yang ada | Sisa risiko |
| --- | --- | --- | --- |
| M1 Improper Credential Usage | API key tertanam di kode, dibaca aplikasi lain, atau tercetak di log | Key di secure storage; input tidak pernah ditampilkan ulang; log error AI tidak memuat key atau body respons | Perangkat di-root dapat membaca storage aplikasi sendiri; key pengguna tetap milik pengguna |
| M4 Input/Output Validation | Pengguna mengirim NIK, telepon, atau email ke layanan AI | Validasi domain `normalizeQuestion` menolak data pribadi sebelum request; respons AI diparse defensif (`parseGeminiText`) | Aturan hanya di klien; tidak ada backend yang memvalidasi ulang |
| M8 Security Misconfiguration | Backup cloud/transfer menyalin database dan preferensi; cleartext HTTP; export komponen | `allowBackup=false`, `fullBackupContent=false`, `dataExtractionRules` mengecualikan seluruh domain; `usesCleartextTraffic=false`; hanya MainActivity launcher yang exported | Debug build tetap bisa di-backup; build release dipakai untuk rilis |
| M9 Insecure Data Storage | Catatan terenkripsi? Data sensitif di prefs? | API key tidak di SharedPreferences; SharePreferences hanya tema/kuota/waktu buka; database tidak ikut backup | Catatan masih plaintext di sandbox SQLite perangkat yang di-root |
| M10 Insufficient Cryptography | Kriptografi buatan sendiri | Tidak ada kriptografi kustom; enkripsi in-transit memakai TLS sistem | Tidak ada certificate pinning; bergantung CA sistem |
| M2 Inadequate Supply Chain | Dependensi usang atau berbahaya | `pubspec.lock` dikunci; build memakai Flutter 3.47.2 dan CI resmi | Tidak ada pemindaian otomatis/SBOM dan pembaruan dependensi masih manual |
| M3 Insecure Authentication/Authorization | Akses data catatan pengguna lain | Tidak ada multi-pengguna/server; data terisolasi oleh sandbox OS | Siapa pun yang memegang perangkat terbuka dapat membaca catatan |
| M5/M7/M6 | (tidak relevan langsung: tidak ada komunikasi server sendiri, proteksi binary sebagian, kualitas kode) | Obfuscation release (`--obfuscate` + split debug info), kode terkelola | Keystore rilis masih debug key dari template; belum ada signing produksi |

## Kontrol utama minggu 15

1. **Backup dan transfer data dimatikan** di `AndroidManifest.xml` ditambah `res/xml/data_extraction_rules.xml` yang mengecualikan domain `root`, `file`, `database`, `sharedpref`, dan `external` untuk cloud backup maupun transfer antardevice.
2. **Cleartext HTTP ditolak eksplisit** lewat `android:usesCleartextTraffic="false"` sehingga konfigurasi tidak bergantung pada default target SDK.
3. **Redaksi log AI** — `AiRepositoryImpl` tidak lagi mencetak isi respons error ke `debugPrint`; hanya jenis error dan status HTTP yang dicatat. Parameter telemetry juga dibatasi daftar putih.
