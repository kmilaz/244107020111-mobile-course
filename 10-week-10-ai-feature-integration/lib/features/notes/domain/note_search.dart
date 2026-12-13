import 'entities/note.dart';

/// Aturan pencarian judul catatan.
///
/// Pencarian tidak membedakan huruf besar/kecil dan mengabaikan spasi di tepi
/// query. Query yang kosong setelah di-trim berarti "tanpa filter", bukan
/// "tidak ada hasil" — perbedaan itu yang menentukan apakah empty state muncul.
List<Note> filterNotesByTitle(List<Note> notes, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return notes;
  return notes
      .where((note) => note.title.toLowerCase().contains(normalized))
      .toList();
}
