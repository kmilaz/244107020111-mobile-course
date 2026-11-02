import '../../../../core/failures.dart';
import '../entities/note.dart';
import '../note_title.dart';
import '../repositories/note_repository.dart';

/// Menambah catatan baru.
///
/// Aturan domainnya ada di sini, bukan di repository: judul kosong ditolak
/// (lewat `normalizeNoteTitle`, aturan yang sama dengan `UpdateNote`) sebelum
/// menyentuh database, dan catatan yang baru dibuat **selalu** bertanda `dirty`
/// karena belum pernah ada di server.
class AddNote {
  const AddNote(this._repository);

  final NoteRepository _repository;

  Future<({Note? note, Failure? failure})> call({
    required String title,
    String body = '',
  }) {
    final normalized = normalizeNoteTitle(title);
    final validTitle = normalized.title;
    if (validTitle == null) {
      return Future.value((note: null, failure: normalized.failure));
    }

    return _repository.insertNote(
      Note(
        title: validTitle,
        body: body,
        updatedAt: DateTime.now(),
        dirty: true,
      ),
    );
  }
}
