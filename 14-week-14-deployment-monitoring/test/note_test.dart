import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_14/features/notes/data/models/note_model.dart';
import 'package:mobile_week_14/features/notes/data/repositories/note_repository_impl.dart';
import 'package:mobile_week_14/features/notes/domain/entities/note.dart';
import 'package:mobile_week_14/features/notes/domain/usecases/sync_notes.dart';
import 'package:mobile_week_14/features/notes/presentation/providers/notes_providers.dart';

import 'support/fake_note_repository.dart';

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

  test('SyncNotes menghitung catatan dirty tanpa id sebagai gagal', () async {
    final repo = FakeNoteRepository(
      items: [
        Note(title: 'tanpa id', updatedAt: DateTime(2026, 12, 13), dirty: true),
      ],
    );

    final result = await SyncNotes(repo).call();

    expect(result.synced, 0);
    expect(result.failed, 1);
    expect(repo.syncedIds, isEmpty);
  });

  test('provider default memasang NoteRepositoryImpl', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(noteRepositoryProvider), isA<NoteRepositoryImpl>());
  });
}
