import '../../../core/failures.dart';

/// Aturan judul catatan — satu sumber untuk `AddNote` dan `UpdateNote`.
///
/// Sebelum perbaikan ini aturan hanya hidup di `AddNote`: catatan baru menolak
/// judul kosong, tetapi catatan lama bisa diubah menjadi judul kosong. Satu
/// fungsi di domain membuat kedua jalur tidak bisa berbeda aturan lagi.
///
/// Mengembalikan judul yang sudah di-trim, atau `Failure` bila kosong — bentuk
/// yang sama dengan kontrak repository, supaya pemanggil tidak perlu melempar
/// exception.
({String? title, Failure? failure}) normalizeNoteTitle(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return (
      title: null,
      failure: const LocalFailure('Judul catatan tidak boleh kosong'),
    );
  }
  return (title: trimmed, failure: null);
}
