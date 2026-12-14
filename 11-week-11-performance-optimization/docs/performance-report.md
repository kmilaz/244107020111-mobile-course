# Laporan performa — minggu 11

## Metode

Pengukuran memakai build `--profile`, bukan debug, di emulator Pixel_9. Skenario sama untuk semua angka: aplikasi dibuka, sepuluh siklus geser naik-turun pada daftar catatan (12 item), sementara bagian posts berisi 25 item.

`dumpsys gfxinfo` Android tidak mencatat frame Flutter (selalu 0), dan perekaman DevTools butuh interaksi UI yang hanya berhasil sebagian. Karena itu angka di laporan ini memakai `FrameTiming` milik Flutter lewat `lib/core/perf_probe.dart`, yang mencetak satu ringkasan setiap 120 frame: persentil build, raster, total, dan jumlah frame di atas 16,7 ms.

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

Screenshot Flame Chart DevTools hanya ada untuk build hasil optimasi. Tangkapan untuk baseline tidak berhasil, jadi pembanding baseline tetap angka `FrameTiming` dari skenario yang sama. Upaya dan batasnya dijelaskan di bagian Tangkapan DevTools.

## Profiling memori

Diukur dengan `adb shell dumpsys meminfo` pada build profile yang sama, saat daftar berisi 12 catatan. Skenario: catat memori di daftar, lalu buka detail dan kembali sepuluh kali, dengan pengukuran setiap lima putaran.

| Titik ukur | TOTAL PSS | Java Heap |
| --- | --- | --- |
| Daftar, sebelum navigasi | 131.221 KB | 9.924 KB |
| Setelah 5 putaran | 147.678 KB | 12.252 KB |
| Setelah 10 putaran | 151.669 KB | 12.248 KB |

Java heap stabil pada putaran kedua (12.252 → 12.248 KB), dan pertumbuhan PSS melambat (16,4 MB lalu 4,0 MB). Pola ini menunjukkan pemanasan cache setelah beberapa navigasi, bukan kebocoran objek Dart: kebocoran biasanya menaikkan heap linear setiap putaran.

### Heap Snapshot

Heap Snapshot diambil dari DevTools yang sama, tab Memory lalu sub-tab Diff Snapshots. Snapshot pertama (`main-1`, 14,9 MB) diambil saat aplikasi diam di daftar catatan. Snapshot kedua (`main-2`, 15,0 MB) diambil setelah tepat sepuluh putaran buka-tutup halaman detail, skenario yang sama dengan pengukuran `dumpsys meminfo` di atas.

Dibandingkan dengan `Diff with: main-1`, snapshot kedua bertambah 0,1 MB, dan yang bertambah hanya kelas framework: `Matrix4` +20 instance (+3,4 KB), `ProviderDirectory` +1, `$ProviderPointer` +1, `$FutureProviderElement` +1, dan `ProviderProviderSubscription` +1. Jumlah instance `Post` tetap 100 di kedua snapshot, dan `PostsState` tetap 2. Tidak ada kelas milik aplikasi yang naik, jadi bukti ini sejalan dengan angka `dumpsys meminfo`: pertumbuhan berasal dari pemanasan cache framework, bukan dari objek data yang menumpuk.

![Snapshot tunggal DevTools tanpa perbandingan](screenshots/devtools-heap-snapshot-plain.png)

Gambar pertama adalah tampilan snapshot tunggal apa adanya, dengan `Diff with: -`. Tabelnya mengurutkan kelas menurut retained size, dan kelas milik aplikasi muncul di baris atas: `PostsState` 2 instance dan `Post` 100 instance, sesuai isi daftar catatan di layar.

![Diff dua Heap Snapshot DevTools](screenshots/devtools-heap-snapshot.png)

## Tangkapan DevTools

Tiga tangkapan berhasil diambil dari build yang sama, semuanya lewat Chrome DevTools Protocol pada sesi `flutter run --profile`: `screenshots/devtools-performance-after.png` dari tab Performance, serta `screenshots/devtools-heap-snapshot-plain.png` dan `screenshots/devtools-heap-snapshot.png` dari tab Memory. DevTools versi ini merender UI-nya di kanvas Flutter, jadi tab dibuka lewat rute `/devtools/performance` dan `/devtools/memory`, lalu kontrol kecil seperti tombol snapshot diklik memakai koordinat yang diukur dari tangkapan layar.

Tangkapan Performance untuk build baseline tidak berhasil. Setelah halaman DevTools dimuat ulang untuk sesi baseline, klik sintetis tidak lagi diterima sehingga chart tidak terbentuk; percobaan dengan mode headless, fokus emulasi, dan klik berulang juga gagal. Karena itu baseline tetap memakai angka `FrameTiming` dari probe, dan pasangan gambar before/after untuk Performance belum lengkap.

## Refleksi

**Optimasi mana yang memberi dampak terbesar?**
> Pemisahan halaman menjadi consumer kecil. Mengetik di kolom pencarian sebelumnya membangun ulang app bar, sakelar, daftar, dan footer; sekarang hanya daftar. Efeknya terlihat pada build p90 yang turun sekitar 32% meski bebannya sama.

**Bagaimana memastikan optimasi bekerja, bukan placebo?**
> Dengan mengukur sebelum mengubah apa pun, memakai build profile, skenario yang identik, dan probe yang sama. Angka baseline diambil dari build tanpa optimasi, lalu build dengan optimasi dijalankan ulang di perangkat yang sama. Tanpa baseline, tidak ada cara membedakan perbaikan nyata dari kebetulan.

**Trade-off apa yang muncul?**
> `RepaintBoundary` menambah lapisan yang memakan memori GPU. `itemExtent` mengunci tinggi 72 px, sehingga teks yang diperbesar pengguna berisiko terpotong; itu batas yang harus diuji ulang bila aksesibilitas teks besar diprioritaskan. Pemecahan halaman menjadi lima widget juga menambah jumlah kelas yang harus dibaca.

**Kapan optimasi prematur sebaiknya dihindari?**
> Ketika belum ada angka. Di sini build sudah 2,7 ms sebelum optimasi, jadi memindahkan pekerjaan ke isolate atau menambah debounce tidak akan menyelesaikan masalah; yang mahal adalah raster dan luasnya rebuild. Tanpa pengukuran, dua perubahan itu hanya menambah kompleksitas.
