# AI log — asisten catatan

Catatan ini merekam prompt yang dipakai aplikasi, keluaran yang benar-benar diterima, keputusan desain, dan dua masalah yang ditemukan saat verifikasi.

## 1. Prompt sistem dan prompt pengguna

System prompt tinggal di `domain/assistant_rules.dart` karena ia bagian dari aturan pemakaian AI, bukan detail tampilan:

```text
Kamu asisten catatan kampus. Jawab dalam Bahasa Indonesia, maksimal 3 kalimat.
Gunakan hanya informasi dari pertanyaan pengguna. Jangan meminta atau mengulang
NIK, nomor telepon, alamat, atau data pribadi lain. Bila pertanyaan di luar
topik catatan dan jadwal kampus, katakan singkat bahwa kamu tidak mengetahuinya.
```

Contoh user prompt: `Apa yang perlu dicatat saat rapat kampus?`

Body permintaan yang dikirim ke Gemini:

```json
{
  "systemInstruction": { "parts": [{ "text": "<system prompt di atas>" }] },
  "contents": [
    { "role": "user", "parts": [{ "text": "Apa yang perlu dicatat saat rapat kampus?" }] }
  ],
  "generationConfig": { "maxOutputTokens": 220, "temperature": 0.2 }
}
```

## 2. Keluaran AI

Setelah kunci asli dipasang, permintaan pertama dijawab dengan benar. Kutipan balasan untuk pertanyaan di atas:

> Hal yang perlu dicatat saat rapat kampus adalah agenda rapat, diskusi penting, dan keputusan yang diambil. Catat juga pembagian tugas serta tenggat waktu penyelesaiannya.

Balasan berbahasa Indonesia, dua kalimat, sesuai batas di system prompt. Jawaban ini yang tampil di `screenshots/asisten-jawaban-asli.png`.

Sebelum kunci dipasang, dua jalur gagal juga dibuktikan di emulator: tanpa kunci aplikasi tidak mengirim apa pun dan menunjuk ikon kunci, sedangkan kunci yang salah menghasilkan `API key ditolak` beserta tombol coba lagi.

Penolakan validasi diperlakukan berbeda dari kegagalan layanan. Pertanyaan kosong, terlalu panjang, atau memuat data pribadi tidak menghasilkan bubble: teksnya dikembalikan ke kolom input dan alasannya tampil tepat di atas kolom itu, sehingga riwayat tetap bersih dan data pribadi tidak pernah menjadi pesan di layar.

![Tanpa kunci API, tidak ada permintaan keluar](screenshots/asisten-tanpa-kunci.png)

![Kunci ditolak layanan, dengan tombol coba lagi](screenshots/asisten-kunci-ditolak.png)

## 3. Model usang: temuan dari uji dengan kunci asli

Percobaan pertama dengan kunci asli berakhir `DioExceptionType.badResponse` status 404. Badan balasan dari Google:

```text
This model models/gemini-2.5-flash is no longer available to new users.
Please update your code to use models/gemini-3.5-flash-lite for the latest
features and improvements.
```

Dua hal terbukti dari peristiwa ini. Pertama, asumsi saya tentang nama model sudah usang; dokumentasi dan contoh di codelab menyebut model yang lebih lama, dan Google menutupnya untuk pengguna baru. Kedua, pemisahan nama model ke satu konstanta terbukti berguna: perbaikannya satu baris, tanpa menyentuh logika lain.

Perbaikan: `gemini-2.5-flash` diganti `gemini-3.5-flash-lite`, lalu permintaan yang sama diulang dan berhasil. Sejak itu, status dan badan balasan error juga dicatat lewat `debugPrint` di mode debug, supaya masalah serupa bisa didiagnosis tanpa membuka kunci API.

## 4. Keputusan desain

Kunci API disimpan di `flutter_secure_storage`, tidak di kode sumber dan tidak di SharedPreferences. Endpoint dan nama model berada di dua konstanta pada `AiRepositoryImpl` supaya mudah diganti.

Aturan diletakkan di domain: system prompt, validasi pertanyaan, dan kuota. `AskAssistant` memotong kuota sebelum request, sehingga permintaan yang ditolak kuota tidak pernah menyentuh jaringan, dan system prompt tidak bisa dilupakan pemanggil.

Pemeriksaan data pribadi berjalan sebelum request. NIK, nomor telepon, dan email ditolak, dan teks yang ditolak tidak dimasukkan ke riwayat percakapan — supaya data sensitif tidak tersimpan di layar, log, maupun state.

Kuota 20 pertanyaan per hari disimpan di SharedPreferences. Ini bukan pengaman tahan manipulasi: pengguna yang menghapus data aplikasi mengembalikan kuotanya. Pengaman yang benar harus berada di backend, dan itu dicatat di README.

Error jaringan diterjemahkan menjadi pesan yang bisa dibaca: 400/401/403 menjadi kunci ditolak, 429 menjadi kuota layanan habis, 5xx menjadi layanan sibuk, dan timeout menjadi masalah jaringan. Kuota harian memakai `QuotaFailure` sendiri, dan `canRetryFailure` memutuskan tombol coba lagi hanya muncul untuk kegagalan yang masuk akal diulang.

## 5. Bug dialog yang ditemukan di emulator

Percobaan pertama menyimpan kunci membuat aplikasi berhenti dengan `'_dependents.isEmpty': is not true`. Penyebabnya, `TextEditingController` untuk dialog dibuat di dalam method, lalu di-dispose tepat setelah `showDialog` selesai, padahal `TextField` masih mendengarkan controller itu selama animasi tutup. Perbaikannya: controller dipindah ke State halaman dan baru di-dispose saat halaman ditutup.

Bug ini tidak tertangkap unit test karena hanya muncul pada siklus hidup dialog; yang menemukannya adalah uji manual di emulator.

## 6. Bukti

`flutter analyze` bersih, `flutter test` 45 lulus (18 di antaranya baru), dan `dart format --set-exit-if-changed lib test` melaporkan 49 berkas tanpa perubahan.

Screenshot: `screenshots/asisten-kosong.png`, `asisten-tanpa-kunci.png`, `asisten-kunci-ditolak.png`, `asisten-privasi.png`, dan `asisten-jawaban-asli.png`.
