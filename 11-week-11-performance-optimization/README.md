# Minggu 11 — Optimasi Performa

### Tujuan

Mengoptimalkan aplikasi yang sudah ada berdasarkan pengukuran, bukan dugaan. Baseline diambil lebih dulu, tiga optimasi diterapkan, lalu build yang sama diukur ulang pada perangkat dan skenario yang sama.

---

### Apa yang diukur

`dumpsys gfxinfo` Android tidak mencatat frame Flutter, dan DevTools membutuhkan perekaman manual. Karena itu aplikasi memakai `lib/core/perf_probe.dart` yang membaca `FrameTiming` Flutter dan mencetak ringkasan setiap 120 frame: persentil build, raster, total, dan jumlah frame di atas 16,7 ms. Probe hanya aktif di build profile dan release.

Skenario: aplikasi dibuka, sepuluh siklus geser naik-turun pada daftar catatan berisi 12 item, sementara bagian posts berisi 25 item.

---

### Tiga optimasi yang diterapkan

**Halaman dipecah menjadi consumer kecil.** `NotesPage` berubah dari `ConsumerWidget` yang menonton empat provider menjadi `StatelessWidget`, dengan app bar, sakelar offline, kolom cari, daftar, dan tombol tambah sebagai widget terpisah. Mengetik di pencarian kini hanya membangun ulang daftar.

**`itemExtent` pada daftar catatan.** Tinggi item dikunci 72 px sesuai `ListTile` dua baris, sehingga layout tidak mengukur setiap item saat scroll.

**`RepaintBoundary` pada dua daftar.** Daftar catatan dan daftar posts dipisah lapisan paint-nya, sehingga menggulir satu daftar tidak memaksa yang lain di-raster ulang.

---

### Hasil

| Metrik | Baseline | Sesudah | Perubahan |
| --- | --- | --- | --- |
| build p90 | 2,68–2,98 ms | 1,82–2,07 ms | sekitar 32% lebih rendah |
| raster p90 | 46,31–48,15 ms | 33,01–40,26 ms | sekitar 25% lebih rendah |
| total p50 | 45,94–54,33 ms | 29,41–33,04 ms | sekitar 39% lebih rendah |
| frame jank | 97,5–99,2% | 79,3–95,1% | turun, belum nol |

Angka lengkap per jendela, termasuk kutipan log, ada di `docs/performance-report.md`.

`flutter analyze` selesai tanpa temuan, `dart format --set-exit-if-changed lib test` melaporkan 50 berkas tanpa perubahan, dan `flutter test` menjalankan 45 test dengan hasil lulus.

![Daftar catatan setelah optimasi](screenshots/daftar-catatan.png)

---

### Cara menjalankan dan mengukur

```bash
cd 11-week-11-performance-optimization
flutter pub get
flutter run --profile
```

Untuk mengulang pengukuran: jalankan aplikasi, lihat log dengan `adb logcat | Select-String PERF`, lalu lakukan sepuluh siklus geser pada daftar catatan. Probe mencetak satu baris setiap 120 frame.

Pemeriksaan kode:

```bash
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

---

### Catatan

Emulator menerjemahkan GLES ke GPU host (`Android Emulator OpenGL ES Translator`), sehingga raster tetap di atas budget 16,7 ms dan jank belum bisa nol. Angka di atas membandingkan dua build pada perangkat yang sama, bukan klaim performa di perangkat pengguna.

Screenshot Flame Chart untuk build hasil optimasi berhasil diambil lewat DevTools yang dijalankan dengan `flutter run --profile` dan dikendalikan dari Chrome memakai Chrome DevTools Protocol: `screenshots/devtools-performance-after.png`. Chart menampilkan bar frame jank merah dan rata-rata 56 FPS saat skenario geser. Tangkapan untuk baseline tidak berhasil karena klik sintetis tidak lagi diterima setelah DevTools dimuat ulang; baseline tetap memakai angka `FrameTiming`.

![Performance DevTools pada build hasil optimasi](screenshots/devtools-performance-after.png)

Memori juga diukur. Setelah sepuluh putaran buka-tutup halaman detail, Java heap stabil di sekitar 12,2 MB dan pertumbuhan PSS melambat. Heap Snapshot DevTools menguatkan temuan itu: snapshot `main-1` (14,9 MB) dan `main-2` (15,0 MB) hanya berbeda 0,1 MB, dan yang bertambah cuma kelas framework seperti `Matrix4` (+20 instance); `Post` tetap 100 instance di keduanya. Angkanya ada di `docs/performance-report.md`.

![Diff dua Heap Snapshot DevTools](screenshots/devtools-heap-snapshot.png)

`itemExtent` mengunci tinggi baris 72 px. Bila pengaturan ukuran teks pengguna diperbesar, tinggi itu perlu diuji ulang; ini trade-off yang tercatat di laporan.

Folder ini adalah salinan aplikasi minggu 10, sesuai persiapan codelab yang meminta optimasi project yang sudah ada.
