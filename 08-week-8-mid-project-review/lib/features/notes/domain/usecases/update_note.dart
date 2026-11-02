import '../../../../core/failures.dart';
import '../entities/note.dart';
import '../note_title.dart';
import '../repositories/note_repository.dart';

/// Menyimpan perubahan lokal pada catatan.
///
/// Aturan domain: judul tidak boleh kosong (aturan yang sama dengan `AddNote`),
/// setiap perubahan lokal memakai **waktu sekarang** sebagai `updatedAt` (dasar
/// aturan konflik *last-write-wins*), dan perubahan **wajib** ditandai `dirty`
/// supaya masuk antrean sinkronisasi. Semua itu tidak boleh bergantung pada
/// widget mana yang menyimpan.
class UpdateNote {
  const UpdateNote(this._repository);

  final NoteRepository _repository;

  Future<({bool ok, Failure? failure})> call({
    required Note note,
    required String title,
    required String body,
  }) {
    final id = note.id;
    if (id == null) {
      return Future.value((
        ok: false,
        failure: const LocalFailure('Catatan belum tersimpan di database'),
      ));
    }

    final normalized = normalizeNoteTitle(title);
    final validTitle = normalized.title;
    if (validTitle == null) {
      return Future.value((ok: false, failure: normalized.failure));
    }

    return _repository.updateNote(
      Note(
        id: id,
        title: validTitle,
        body: body,
        updatedAt: DateTime.now(),
        dirty: true,
      ),
    );
  }
}
