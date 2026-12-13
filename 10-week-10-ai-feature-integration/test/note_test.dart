import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_10/core/failures.dart';
import 'package:mobile_week_10/features/notes/data/models/note_model.dart';
import 'package:mobile_week_10/features/notes/domain/entities/note.dart';
import 'package:mobile_week_10/features/notes/domain/repositories/note_repository.dart';
import 'package:mobile_week_10/features/notes/domain/usecases/sync_notes.dart';
import 'package:mobile_week_10/features/notes/presentation/providers/notes_providers.dart';

/// Repository palsu: mengimplementasikan **kontrak domain**, tanpa SQLite.
///
/// Tidak ada `openDb` dan tidak ada plugin — seluruh domain bisa diuji di VM
/// biasa tanpa emulator.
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

void main() {
  test('NoteModel.fromMap aman terhadap field yang hilang', () {
    final model = NoteModel.fromMap({'title': 'Belanja'});
    expect(model.title, 'Belanja');
    expect(model.body, '');
    expect(model.dirty, isFalse);
    expect(model.id, isNull);
  });

  test('flag dirty bertahan pada serialisasi', () {
    final model = NoteModel(
      title: 'a',
      updatedAt: DateTime(2026, 9, 18),
      dirty: true,
    );
    final restored = NoteModel.fromMap(model.toMap());
    expect(restored.dirty, isTrue);
    expect(restored.updatedAt, model.updatedAt);
  });

  test('SyncNotes mengirim hanya catatan dirty, satu per satu', () async {
    final repo = FakeNoteRepository(
      items: [
        Note(id: 1, title: 'a', updatedAt: DateTime(2026, 10, 13), dirty: true),
        Note(id: 2, title: 'b', updatedAt: DateTime(2026, 10, 13)),
        Note(id: 3, title: 'c', updatedAt: DateTime(2026, 10, 13), dirty: true),
      ],
    );

    final result = await SyncNotes(repo).call();

    expect(result.synced, 2);
    expect(repo.syncedIds, [1, 3], reason: 'hanya catatan dirty yang dikirim');
  });

  test('SyncNotes tidak melakukan apa-apa saat antrean kosong', () async {
    final repo = FakeNoteRepository(
      items: [Note(id: 1, title: 'a', updatedAt: DateTime(2026, 10, 13))],
    );

    final result = await SyncNotes(repo).call();

    expect(result.synced, 0);
    expect(repo.syncedIds, isEmpty);
  });

  test('provider sukses dengan repository palsu', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(
            items: [
              Note(id: 1, title: 'Tes', updatedAt: DateTime(2026, 10, 13)),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notes = await container.read(notesProvider.future);

    expect(notes, hasLength(1));
    expect(notes.single.title, 'Tes');
    expect(container.read(dirtyCountProvider), 0);
  });

  test('provider error dengan repository palsu', () async {
    // Riverpod 3 mencoba ulang provider yang gagal (sampai 10x dengan backoff),
    // sehingga `.future` menggantung alih-alih melempar. `retry: null`
    // mematikan percobaan ulang itu.
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(throwError: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(notesProvider.future),
      throwsA(isA<Exception>()),
    );
  });

  test('add mengembalikan Failure tanpa melempar saat judul kosong', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(FakeNoteRepository()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(notesProvider.future);

    final failure = await container
        .read(notesProvider.notifier)
        .add(title: '   ');

    expect(failure?.message, 'Judul catatan tidak boleh kosong');
    expect(container.read(notesProvider).value, isEmpty);
  });

  test(
    'updateNote mengembalikan Failure tanpa melempar saat judul kosong',
    () async {
      final note = Note(
        id: 1,
        title: 'lama',
        updatedAt: DateTime(2026, 12, 13),
      );
      final container = ProviderContainer(
        overrides: [
          noteRepositoryProvider.overrideWithValue(
            FakeNoteRepository(items: [note]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(notesProvider.future);

      final failure = await container
          .read(notesProvider.notifier)
          .updateNote(note: note, title: '  ', body: '');

      expect(failure?.message, 'Judul catatan tidak boleh kosong');
    },
  );

  test('kegagalan repository dikembalikan, bukan dilempar', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(failWrites: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(notesProvider.future);

    final addFailure = await container
        .read(notesProvider.notifier)
        .add(title: 'baru');
    final removeFailure = await container
        .read(notesProvider.notifier)
        .remove(99);

    expect(addFailure?.message, 'database penuh');
    expect(removeFailure?.message, 'database penuh');
  });

  test('sync mengembalikan jumlah dan failure secara eksplisit', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(
            items: [
              Note(
                id: 1,
                title: 'a',
                updatedAt: DateTime(2026, 12, 13),
                dirty: true,
              ),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(notesProvider.future);

    final result = await container.read(notesProvider.notifier).sync();

    expect(result.failure, isNull);
    expect(result.synced, 1);
  });

  test('sync melaporkan jumlah gagal dan tidak menandai bersih', () async {
    final repo = FakeNoteRepository(
      items: [
        Note(id: 1, title: 'a', updatedAt: DateTime(2026, 12, 13), dirty: true),
        Note(id: 2, title: 'b', updatedAt: DateTime(2026, 12, 13), dirty: true),
      ],
    )..failSyncIds.add(2);
    final container = ProviderContainer(
      overrides: [noteRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    await container.read(notesProvider.future);

    final result = await container.read(notesProvider.notifier).sync();

    expect(result.failure, isNull);
    expect(result.synced, 1);
    expect(result.failed, 1);
    expect(repo.syncedIds, [
      1,
    ], reason: 'yang gagal tidak boleh ditandai bersih');
  });
}
