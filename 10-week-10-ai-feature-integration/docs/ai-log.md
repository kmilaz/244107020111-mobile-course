# AI log — asisten catatan

Catatan ini merekam prompt yang dipakai aplikasi, keluaran yang benar-benar diterima, keputusan desain, dan bug yang ditemukan saat verifikasi.

## 1. Prompt sistem dan prompt pengguna

System prompt tinggal di `domain/assistant_rules.dart` karena ia bagian dari aturan pemakaian AI, bukan detail tampilan:

```text
Kamu asisten catatan kampus. Jawab dalam Bahasa Indonesia, maksimal 3 kalimat.
Gunakan hanya informasi dari pertanyaan pengguna. Jangan meminta atau mengulang
NIK, nomor telepon, alamat, atau data pribadi lain. Bila pertanyaan di luar
topik catatan dan jadwal kampus, katakan singkat bahwa kamu tidak mengetahuinya.
```

Contoh user prompt: `Apa jadwal kuliah senin?`

Body permintaan yang dikirim ke Gemini:

```json
{
  "systemInstruction": { "parts": [{ "text": "<system prompt di atas>" }] },
  "contents": [
    { "role": "user", "parts": [{ "text": "Apa jadwal kuliah senin?" }] }
  ],
  "generationConfig": { "maxOutputTokens": 220, "temperature": 0.2 }
}
```

## 2. Output awal AI dan batas pengujian

Tidak ada API key valid saat pengerjaan, jadi jalur sukses tidak bisa dibuktikan dengan balasan sungguhan. Yang dibuktikan adalah permintaan benar-benar keluar dan balasan error dipetakan dengan benar.

Dengan kunci dummy, Gemini menolak permintaan dan aplikasi menampilkan `API key ditolak. Periksa kembali kunci di menu kunci.` beserta tombol coba lagi. Tanpa kunci, aplikasi tidak mengirim apa pun dan menampilkan `API key belum diatur. Buka ikon kunci di kanan atas untuk mengisinya.`

Bentuk balasan yang diharapkan diuji lewat `parseGeminiText` dengan contoh JSON, bukan balasan sungguhan. Ini keterbatasan yang dicatat, bukan klaim bahwa jalur sukses sudah terbukti.

## 3. Keputusan desain

Kunci API disimpan di `flutter_secure_storage`, tidak di kode sumber dan tidak di SharedPreferences. Endpoint dan nama model berada di dua konstanta pada `AiRepositoryImpl` supaya mudah diganti tanpa menyentuh logika lain.

Aturan diletakkan di domain: system prompt, validasi pertanyaan, dan kuota. `AskAssistant` memotong kuota sebelum request, sehingga permintaan yang ditolak kuota tidak pernah menyentuh jaringan, dan system prompt tidak bisa dilupakan pemanggil.

Pemeriksaan data pribadi berjalan sebelum request. NIK, nomor telepon, dan email ditolak, dan teks yang ditolak tidak dimasukkan ke riwayat percakapan — supaya data sensitif tidak tersimpan di layar, log, maupun state.

Kuota 20 pertanyaan per hari disimpan di SharedPreferences. Ini bukan pengaman tahan manipulasi: pengguna yang menghapus data aplikasi mengembalikan kuotanya. Pengaman yang benar harus berada di backend, dan itu dicatat di README.

Error jaringan diterjemahkan menjadi pesan yang bisa dibaca: 400/401/403 menjadi kunci ditolak, 429 menjadi kuota layanan habis, 5xx menjadi layanan sibuk, dan timeout menjadi masalah jaringan.

## 4. Bug yang ditemukan saat verifikasi

Percobaan pertama menyimpan kunci membuat aplikasi berhenti dengan `'_dependents.isEmpty': is not true`. Penyebabnya, `TextEditingController` untuk dialog dibuat di dalam method, lalu di-dispose tepat setelah `showDialog` selesai, padahal `TextField` masih mendengarkan controller itu selama animasi tutup. Perbaikannya: controller dipindah ke State halaman dan baru di-dispose saat halaman ditutup.

Bug ini tidak tertangkap unit test karena hanya muncul pada siklus hidup dialog; yang menemukannya adalah uji manual di emulator.

## 5. Bukti

`flutter analyze` bersih, `flutter test` 40 lulus (13 di antaranya baru), dan `dart format --set-exit-if-changed lib test` melaporkan 48 berkas tanpa perubahan.

Screenshot: `screenshots/asisten-kosong.png`, `asisten-tanpa-kunci.png`, `asisten-kunci-ditolak.png`, dan `asisten-privasi.png`.
