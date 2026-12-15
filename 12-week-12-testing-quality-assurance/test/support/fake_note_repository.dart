import 'package:mobile_week_12/core/failures.dart';
import 'package:mobile_week_12/features/notes/domain/entities/note.dart';
import 'package:mobile_week_12/features/notes/domain/repositories/note_repository.dart';

/// Repository palsu: mengimplementasikan **kontrak domain**, tanpa SQLite.
///
/// Tidak ada `openDb` dan tidak ada plugin — seluruh domain dan UI bisa diuji di
/// VM biasa tanpa emulator.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({
    List<Note> items = const [],
    this.throwError = false,
    this.failWrites = false,
  }) : _items = [...items];

  final List<Note> _items;
  final bool throwError;

  /// Membuat insert, update, dan delete mengembalikan `Failure`, bukan melempar.
  final bool failWrites;

  /// Mencatat id mana saja yang ditandai bersih — bukti penandaan PER BARIS.
  final List<int> syncedIds = [];

  /// Id yang sengaja gagal ditandai bersih, untuk menguji laporan kegagalan.
  final Set<int> failSyncIds = {};

  /// Isi repository saat ini, untuk diperiksa setelah aksi UI.
  List<Note> get stored => List.unmodifiable(_items);

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes() async {
    if (throwError) throw Exception('db locked (simulasi)');
    return (notes: List.of(_items), failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> getNote(int id) async {
    for (final item in _items) {
      if (item.id == id) return (note: item, failure: null);
    }
    return (note: null, failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> insertNote(Note note) async {
    if (failWrites) {
      return (note: null, failure: const LocalFailure('database penuh'));
    }
    final stored = Note(
      id: _items.length + 1,
      title: note.title,
      body: note.body,
      updatedAt: note.updatedAt,
      dirty: note.dirty,
    );
    _items.add(stored);
    return (note: stored, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> updateNote(Note note) async {
    if (failWrites) {
      return (ok: false, failure: const LocalFailure('database penuh'));
    }
    final index = _items.indexWhere((item) => item.id == note.id);
    if (index != -1) _items[index] = note;
    return (ok: true, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> deleteNote(int id) async {
    if (failWrites) {
      return (ok: false, failure: const LocalFailure('database penuh'));
    }
    _items.removeWhere((item) => item.id == id);
    return (ok: true, failure: null);
  }

  @override
  Future<({List<Note> notes, Failure? failure})> fetchDirty() async {
    // Antrean: perubahan TERLAMA lebih dulu, sama seperti query aslinya.
    final dirty = _items.where((item) => item.dirty).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return (notes: dirty, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> markSynced(int id) async {
    if (failSyncIds.contains(id)) {
      return (ok: false, failure: const LocalFailure('server menolak'));
    }
    syncedIds.add(id);
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1) return (ok: true, failure: null);
    final old = _items[index];
    _items[index] = Note(
      id: old.id,
      title: old.title,
      body: old.body,
      updatedAt: old.updatedAt,
      dirty: false,
    );
    return (ok: true, failure: null);
  }
}
