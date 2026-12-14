# Minggu 10 — Integrasi Fitur AI

### Tujuan

Menambah satu fitur AI ke aplikasi yang sudah ada, lalu membuktikan bahwa fitur itu aman dan bisa gagal dengan rapi: kunci API tidak bocor, data pribadi tidak terkirim, biaya dibatasi, dan setiap kegagalan punya pesan serta jalan keluar. Fitur yang dipilih adalah asisten chat untuk catatan kampus.

---

### Fitur: Asisten catatan

Ikon bintang di halaman daftar membuka layar percakapan. Pengguna mengetik pertanyaan, aplikasi mengirimkannya ke Gemini beserta system prompt, lalu jawabannya muncul sebagai bubble. Riwayat percakapan hanya hidup selama layar terbuka, karena tidak ada kebutuhan menyimpannya untuk tugas ini.

Yang perlu diketahui pengguna ditulis di layar kosong: batas 20 pertanyaan per hari, dan penegasan bahwa NIK, nomor telepon, serta email tidak dikirim.

---

### Arsitektur

Fitur ini berdiri sendiri di `lib/features/assistant/` dengan tiga lapisan yang sama seperti fitur lain:

- `domain/` memegang aturan: system prompt, validasi pertanyaan, kuota harian, dan use case `AskAssistant`
- `data/` memegang Gemini API, secure storage untuk kunci, dan penghitung kuota di SharedPreferences
- `presentation/` hanya menampilkan percakapan dan mengirim input

`domain` tidak mengimpor Flutter, Dio, secure storage, maupun SharedPreferences; kontrak `AiRepository` dan `QuotaStore` ada di domain, implementasinya di data. Halaman dihubungkan lewat rute `/assistant`, sehingga fitur catatan tidak mengimpor apa pun dari fitur asisten.

---

### Prompt design

System prompt ditulis di domain karena ia aturan, bukan tampilan. Isinya menetapkan bahasa, panjang jawaban, sumber informasi, dan larangan meminta data pribadi:

```text
Kamu asisten catatan kampus. Jawab dalam Bahasa Indonesia, maksimal 3 kalimat.
Gunakan hanya informasi dari pertanyaan pengguna. Jangan meminta atau mengulang
NIK, nomor telepon, alamat, atau data pribadi lain. Bila pertanyaan di luar
topik catatan dan jadwal kampus, katakan singkat bahwa kamu tidak mengetahuinya.
```

`generationConfig` membatasi `maxOutputTokens` 220 dan `temperature` 0,2, supaya jawaban pendek dan tidak melebar. Prompt lengkap, body permintaan, dan batas pengujian ada di `docs/ai-log.md`.

---

### Privasi dan biaya

| Risiko | Mitigasi |
| --- | --- |
| Data pribadi terkirim ke layanan AI | NIK, nomor telepon, dan email ditolak sebelum request; teks yang ditolak tidak masuk riwayat percakapan |
| Kunci API bocor | Kunci disimpan di secure storage, tidak di kode sumber maupun SharedPreferences |
| Biaya melonjak | Kuota 20 pertanyaan per hari, `maxOutputTokens` 220, dan input dibatasi 500 karakter |
| Layanan AI error atau lambat | Pesan spesifik per jenis kegagalan, tombol coba lagi, dan percakapan tidak hilang |
| Respons tidak relevan | System prompt membatasi topik; jawaban yang tidak bisa diurai ditolak sebagai kegagalan, bukan ditampilkan mentah |

Kuota disimpan di perangkat, jadi pengguna yang menghapus data aplikasi mengembalikan kuotanya. Untuk pemakaian nyata, pembatas biaya harus berada di backend; itu keterbatasan yang disengaja pada tugas ini, bukan pengaman penuh.

---

### Fallback

Setiap kegagalan berakhir dengan pesan yang bisa dibaca, di tempat yang sesuai. Penolakan validasi, yaitu pertanyaan kosong, terlalu panjang, atau memuat data pribadi, tampil sebagai pesan di atas kolom input dan teksnya dikembalikan supaya bisa diperbaiki; riwayat percakapan tetap bersih, dan data pribadi tidak pernah masuk ke layar sebagai pesan. Kegagalan dari layanan AI tampil sebagai bubble di percakapan, dengan tombol `Coba lagi` hanya bila mengulang masuk akal. Kuota harian tidak menawarkan tombol itu karena mencoba lagi hari ini tidak akan berhasil.

---

### Cara menjalankan

```bash
cd 10-week-10-ai-feature-integration
flutter pub get
flutter run
```

Aplikasi berjalan tanpa kunci API. Untuk mencoba jalur sungguhan, buka ikon kunci di kanan atas, tempel kunci Gemini, lalu simpan. Kunci disimpan di secure storage perangkat.

Pemeriksaan:

```bash
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

---

### Hasil

`flutter analyze` selesai tanpa temuan, `dart format --set-exit-if-changed lib test` melaporkan 49 berkas tanpa perubahan, dan `flutter test` menjalankan 45 test dengan hasil lulus. Delapan belas test baru menutup aturan input, kuota harian, isi system prompt, parsing balasan, pemetaan error jaringan, penolakan data pribadi, dan aturan tombol coba lagi.

Di emulator, jalur sukses dan dua jalur gagal diuji. Yang tampil di bawah adalah keadaan final: layar kosong, jawaban asli dari Gemini, dan penolakan pertanyaan yang memuat NIK. Bukti untuk dua jalur gagal lainnya, yaitu tanpa kunci dan kunci yang ditolak layanan, ada di `docs/ai-log.md`.

Setelah kunci asli dipasang, pertanyaan `Apa yang perlu dicatat saat rapat kampus?` dijawab dalam Bahasa Indonesia dengan dua kalimat, sesuai batas di system prompt.

![Layar asisten saat kosong](screenshots/asisten-kosong.png)

![Jawaban asli dari Gemini setelah kunci dipasang](screenshots/asisten-jawaban-asli.png)

![Pertanyaan berisi NIK ditolak dan tidak disimpan di riwayat](screenshots/asisten-privasi.png)

---

### Refleksi

1. Fitur AI mana yang Anda integrasikan dan mengapa?
> Chat asisten untuk catatan kampus. Saya memilih chat karena jalur gagalnya paling jelas dan paling murah diuji: tanpa kunci, kunci salah, kuota habis, dan koneksi putus semuanya bisa dipicu tanpa data pengguna. OCR dan speech-to-text akan menambah izin kamera atau mikrofon yang tidak diperlukan untuk membuktikan alur inti.

2. Bagaimana Anda melindungi privasi pengguna saat menggunakan AI API?
> Tiga lapis. Kunci disimpan di secure storage dan tidak pernah masuk kode. System prompt melarang model meminta data pribadi. Yang paling menentukan adalah pemeriksaan sebelum request: NIK, nomor telepon, dan email ditolak di domain, dan teks yang ditolak tidak dimasukkan ke riwayat, sehingga data sensitif tidak pernah terkirim dan tidak tersimpan di layar.

3. Fallback apa yang Anda sediakan jika layanan AI error?
> Setiap jenis kegagalan punya pesan sendiri: kunci belum diatur, kunci ditolak, kuota layanan habis, server sibuk, dan koneksi terlalu lama. Pesan muncul di dalam percakapan, bukan sebagai dialog yang menutupi konteks, dan bubble kesalahan terakhir punya tombol coba lagi yang mengulang pertanyaan terakhir.

4. Satu hal yang Anda pelajari tentang UX fitur AI di mobile?
> Pengguna perlu tahu batas dan alasannya sebelum mengetik, bukan setelah ditolak. Karena itu batas kuota dan larangan data pribadi ditulis di layar kosong. Pelajaran kedua datang dari bug: dialog yang menutup dengan animasi masih memakai controller-nya, jadi pembersihan resource tidak boleh dilakukan tepat setelah `showDialog` selesai.

---

### Catatan

Nama model sempat menjadi masalah nyata. Versi pertama memakai `gemini-2.5-flash` dan permintaan dengan kunci asli dijawab 404: Google menyatakan model itu tidak lagi tersedia untuk pengguna baru dan menyarankan `gemini-3.5-flash-lite`. Setelah konstanta model diganti, permintaan yang sama berhasil. Peristiwanya tercatat di `docs/ai-log.md` bagian 3.

Pelajaran yang saya ambil: nama model adalah dependensi yang berubah menurut waktu, bukan detail tetap. Karena itu nama model dipisah ke satu konstanta, dan status serta badan balasan error dicatat di mode debug supaya masalah seperti ini bisa didiagnosis tanpa membuka kunci API.
