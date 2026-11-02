## Masalah

<!-- Apa yang salah atau kurang, dan siapa yang terdampak. Sertakan nomor issue. -->

Closes #

## Solusi

<!-- Perubahan apa yang dibuat, dan mengapa di layer itu. -->

## Cara uji

<!-- Langkah manual yang bisa diikuti reviewer. Sebutkan berkas test yang relevan. -->

1.
2.

```bash
cd 08-week-8-mid-project-review
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

## Screenshot

<!-- Wajib bila perubahan terlihat di layar. Hapus bagian ini bila tidak ada perubahan tampilan. -->

| Sebelum | Sesudah |
| --- | --- |
|  |  |

## Checklist author

- [ ] Satu PR berisi satu fitur, kurang dari 300 baris perubahan
- [ ] `flutter analyze` bersih
- [ ] `dart format --set-exit-if-changed lib test` tidak mengubah berkas
- [ ] `flutter test` hijau
- [ ] Perubahan perilaku disertai test yang gagal sebelum perbaikan
- [ ] Issue tertutup otomatis lewat `Closes #`
- [ ] Tidak ada import lintas layer di `domain`
