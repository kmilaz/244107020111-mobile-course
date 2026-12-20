# Risk Register

Skala: Kemungkinan (Rendah/Sedang/Tinggi), Dampak (Rendah/Sedang/Tinggi). Status: `Mitigated`, `Accepted`, `Open`.

| ID | Risiko | Kemungkinan | Dampak | Status | Keputusan / mitigasi | Tindak lanjut |
| --- | --- | --- | --- | --- | --- | --- |
| RSK-001 | Database catatan terbaca pada perangkat yang di-root | Rendah | Sedang | Accepted | Perangkat target tidak di-root; sandbox OS melindungi data; backup cloud/transfer sudah dimatikan sehingga penyalinan tidak lewat jalur resmi. Enkripsi SQLite (SQLCipher) belum dipakai karena menambah dependensi native dan manajemen kunci baru. | Tinjau ulang bila menambah data sangat sensitif atau target perangkat bersama |
| RSK-002 | Serangan MITM dengan CA palsu karena tidak ada certificate pinning | Rendah | Sedang | Accepted | Semua endpoint memakai HTTPS dengan trust store sistem; pinning sertifikat berisiko mematahkan aplikasi saat rotasi sertifikat tanpa backend sendiri. | Tambah pinning saat ada CA/CDN yang dikendalikan |
| RSK-003 | Release APK ditandatangani debug keystore | Sedang | Tinggi | Open (tidak boleh dipublikasikan) | Template Flutter menandatangani release dengan debug key. Keystore produksi harus dibuat di luar repo dan dipasang lewat GitHub Actions Secrets. | Wajib sebelum unggah Play Store |
| RSK-004 | Kuota AI harian dihitung di perangkat dan dapat dimanipulasi pengguna | Sedang | Rendah | Accepted | Kuota hanya pencegah pemakaian tak sengaja; tanpa backend sendiri, penegakan sejati ada di pembatasan project/API key Google. | Pindahkan ke backend bila aplikasi dipakai luas |
| RSK-005 | Dependensi usang/rentan tidak terdeteksi otomatis | Sedang | Sedang | Open | Versi dikunci `pubspec.lock`; belum ada Dependabot/SBOM. | Aktifkan pembaruan otomatis dan audit berkala |
| RSK-006 | Simbol obfuscation dapat diunduh dari artefak CI selama 7 hari | Rendah | Rendah | Accepted | Repositori hanya bisa dibaca pemilik; artefak kadaluwarsa. Untuk rilis publik, simbol perlu disimpan di lokasi terbatas. | Batasi akses artefak saat rilis produksi |

## Risiko yang ditutup pada minggu 15

| ID | Risiko | Status | Bukti |
| --- | --- | --- | --- |
| SEC-001 | Backup cloud dan transfer perangkat dapat menyalin database dan preferensi | Mitigated | `AndroidManifest.xml` (`allowBackup=false`, `fullBackupContent=false`, `dataExtractionRules`), `res/xml/data_extraction_rules.xml`, `test/security_config_test.dart`, dump `aapt2` APK |
| SEC-002 | Isi respons error AI tercetak ke log debug | Mitigated | `ai_repository_impl.dart` tidak lagi mencetak body; test regresi `isi respons error tidak ikut dicatat di log` |
| SEC-003 | Cleartext HTTP tidak dinyatakan eksplisit | Mitigated | `usesCleartextTraffic=false` di manifest; test `cleartext HTTP ditolak`; dump `aapt2` APK |
