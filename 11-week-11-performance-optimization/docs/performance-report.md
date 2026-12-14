# Laporan performa — minggu 11

## Metode

Pengukuran memakai build `--profile`, bukan debug, di emulator Pixel_9. Skenario sama untuk semua angka: aplikasi dibuka, sepuluh siklus geser naik-turun pada daftar catatan (12 item), sementara bagian posts berisi 25 item.

`dumpsys gfxinfo` Android tidak mencatat frame Flutter (selalu 0), dan DevTools membutuhkan interaksi UI yang tidak bisa direkam di lingkungan ini. Karena itu pengukuran memakai `FrameTiming` milik Flutter lewat `lib/core/perf_probe.dart`, yang mencetak satu ringkasan setiap 120 frame: persentil build, raster, total, dan jumlah frame di atas 16,7 ms.

## Baseline

| Jendela | Frame | Jank | total p50 | total p90 | build p90 | raster p90 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 122 | 97,5% | 45,94 ms | 80,79 ms | 2,68 ms | 48,15 ms |
| 2 | 120 | 99,2% | 54,33 ms | 79,78 ms | 2,98 ms | 46,31 ms |

Build sudah cepat, tetapi raster menjadi bottleneck. Temuan lengkap ada di `performance-findings.md`.

## Optimasi yang diterapkan

**Halaman dipecah menjadi consumer kecil.** `NotesPage` sekarang `StatelessWidget`; app bar, sakelar offline, kolom cari, daftar, dan tombol tambah punya widget sendiri. Mengetik di pencarian hanya membangun ulang daftar, bukan seluruh halaman. Ini penerapan teknik `select`/consumer sempit dari codelab, dipakai lewat pemisahan widget karena provider yang ditonton memang berbeda per bagian.

**`itemExtent` pada daftar catatan.** Tinggi item dikunci 72 px, sesuai tinggi `ListTile` dua baris, sehingga layout tidak mengukur tiap item saat scroll.

**`RepaintBoundary` pada dua daftar.** Daftar catatan dan daftar posts dipisah lapisan paint-nya, sehingga menggulir satu daftar tidak memaksa yang lain di-raster ulang.

Ketiganya dipilih karena menyerang penyebab yang terukur: rebuild yang terlalu luas (build), pengukuran item berulang (layout), dan raster yang saling menunggu.

## Hasil sesudah optimasi

| Jendela | Frame | Jank | total p50 | total p90 | build p90 | raster p90 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 122 | 87,7% | 31,55 ms | 84,02 ms | 2,07 ms | 40,26 ms |
| 2 | 122 | 95,1% | 33,04 ms | 51,84 ms | 1,89 ms | 33,49 ms |
| 3 | 121 | 79,3% | 29,41 ms | 48,42 ms | 1,82 ms | 33,01 ms |

Perbandingan ringkas:

| Metrik | Baseline | Sesudah | Perubahan |
| --- | --- | --- | --- |
| build p90 | 2,68–2,98 ms | 1,82–2,07 ms | sekitar 32% lebih rendah |
| raster p90 | 46,31–48,15 ms | 33,01–40,26 ms | sekitar 25% lebih rendah |
| total p50 | 45,94–54,33 ms | 29,41–33,04 ms | sekitar 39% lebih rendah |
| jank | 97,5–99,2% | 79,3–95,1% | turun, belum hilang |

## Batas dan kejujuran angka

Emulator menerjemahkan GLES ke GPU host (`Android Emulator OpenGL ES Translator`), sehingga raster tetap jauh di atas budget 16,7 ms dan jank belum bisa nol. Angka ini membandingkan dua build pada perangkat yang sama, bukan klaim performa di perangkat pengguna.

Screenshot Flame Chart DevTools belum ada karena perekaman membutuhkan interaksi UI DevTools yang tidak tersedia di lingkungan ini. Bukti yang dipakai adalah angka `FrameTiming` dari skenario yang sama; kalau DevTools dibuka manual, rekamannya bisa ditambahkan ke folder `screenshots/`.

## Profiling memori

Diukur dengan `adb shell dumpsys meminfo` pada build profile yang sama, saat daftar berisi 12 catatan. Skenario: catat memori di daftar, lalu buka detail dan kembali sepuluh kali, dengan pengukuran setiap lima putaran.

| Titik ukur | TOTAL PSS | Java Heap |
| --- | --- | --- |
| Daftar, sebelum navigasi | 131.221 KB | 9.924 KB |
| Setelah 5 putaran | 147.678 KB | 12.252 KB |
| Setelah 10 putaran | 151.669 KB | 12.248 KB |

Java heap stabil pada putaran kedua (12.252 → 12.248 KB), dan pertumbuhan PSS melambat (16,4 MB lalu 4,0 MB). Pola ini menunjukkan pemanasan cache setelah beberapa navigasi, bukan kebocoran objek Dart: kebocoran biasanya menaikkan heap linear setiap putaran.

Heap Snapshot DevTools belum diambil karena alasan yang sama dengan Flame Chart: butuh interaksi UI DevTools. Bila DevTools dibuka manual, snapshot sebelum dan sesudah sepuluh putaran bisa ditambahkan ke `screenshots/`.

## Refleksi

**Optimasi mana yang memberi dampak terbesar?**
> Pemisahan halaman menjadi consumer kecil. Mengetik di kolom pencarian sebelumnya membangun ulang app bar, sakelar, daftar, dan footer; sekarang hanya daftar. Efeknya terlihat pada build p90 yang turun sekitar 32% meski bebannya sama.

**Bagaimana memastikan optimasi bekerja, bukan placebo?**
> Dengan mengukur sebelum mengubah apa pun, memakai build profile, skenario yang identik, dan probe yang sama. Angka baseline diambil dari build tanpa optimasi, lalu build dengan optimasi dijalankan ulang di perangkat yang sama. Tanpa baseline, tidak ada cara membedakan perbaikan nyata dari kebetulan.

**Trade-off apa yang muncul?**
> `RepaintBoundary` menambah lapisan yang memakan memori GPU. `itemExtent` mengunci tinggi 72 px, sehingga teks yang diperbesar pengguna berisiko terpotong; itu batas yang harus diuji ulang bila aksesibilitas teks besar diprioritaskan. Pemecahan halaman menjadi lima widget juga menambah jumlah kelas yang harus dibaca.

**Kapan optimasi prematur sebaiknya dihindari?**
> Ketika belum ada angka. Di sini build sudah 2,7 ms sebelum optimasi, jadi memindahkan pekerjaan ke isolate atau menambah debounce tidak akan menyelesaikan masalah; yang mahal adalah raster dan luasnya rebuild. Tanpa pengukuran, dua perubahan itu hanya menambah kompleksitas.
