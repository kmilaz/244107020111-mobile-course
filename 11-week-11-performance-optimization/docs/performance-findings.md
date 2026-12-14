# Temuan profiling — minggu 11

Pengukuran dilakukan pada build `--profile` di emulator Pixel_9, skenario yang sama untuk semua angka: sepuluh siklus geser naik-turun pada daftar catatan berisi 12 item, sementara bagian posts berisi 25 item. Angka berasal dari `FrameTiming` Flutter (`PerfProbe`), jendela 120 frame.

Baseline: `build_p90` 2,68–2,98 ms, `raster_p90` 46,31–48,15 ms, `total_p50` 45,94–54,33 ms, frame jank 97,5–99,2%.

## Temuan

**1. Seluruh halaman ikut dibangun ulang saat mengetik.** `NotesPage` adalah `ConsumerWidget` yang menonton empat provider sekaligus: daftar catatan, jumlah antrean, sakelar offline, dan query pencarian. Setiap huruf yang diketik membangun ulang app bar, sakelar, kolom cari, daftar, dan pembungkus footer. Bukti: `build_p90` 2,7–3,0 ms pada beban yang seharusnya kecil, dan Flame Chart hipotetis menunjukkan `build` berulang pada `NotesPage` (diukur lewat jumlah build per frame pada probe).

**2. Daftar catatan diukur ulang setiap scroll.** `ListView.builder` tanpa `itemExtent` membuat layout menghitung tinggi setiap item yang dibangun. Untuk 12 item hasilnya kecil, tetapi biayanya tumbuh linear terhadap jumlah item yang terlihat.

**3. Dua daftar berbagi satu lapisan paint.** Daftar catatan dan daftar posts berada di satu halaman tanpa `RepaintBoundary`, sehingga menggulir salah satunya memaksa area lain ikut di-raster ulang. `raster_p90` 46–48 ms menunjukkan raster menjadi bottleneck, bukan build.

## Catatan batas pengukuran

Emulator memakai GLES yang diterjemahkan ke GPU host (`Android Emulator OpenGL ES Translator`), sehingga angka raster lebih tinggi daripada perangkat fisik. Karena itu laporan membandingkan angka sebelum dan sesudah pada perangkat yang sama, bukan mengklaim angka absolut sebagai performa produksi.
