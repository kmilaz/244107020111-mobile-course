import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_14/core/failures.dart';
import 'package:mobile_week_14/data/local/db.dart';
import 'package:mobile_week_14/features/notes/data/repositories/note_repository_impl.dart';
import 'package:mobile_week_14/features/notes/domain/entities/note.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Menguji implementasi SQLite sungguhan lewat FFI, bukan fake.
///
/// Database dihapus sebelum tiap test supaya baris tidak menumpuk antartest.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late NoteRepositoryImpl repository;
  late String dbPath;

  setUp(() {
    dbPath = p.join(
      Directory.systemTemp.path,
      'notes_ffi_${pid}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    repository = NoteRepositoryImpl(() => openNotesDbAt(dbPath));
  });

  tearDown(() async {
    if (await databaseExists(dbPath)) await deleteDatabase(dbPath);
  });

  Note note({
    int? id,
    String title = 'Belanja',
    String body = '',
    DateTime? updatedAt,
    bool dirty = true,
  }) => Note(
    id: id,
    title: title,
    body: body,
    updatedAt: updatedAt ?? DateTime(2026, 12, 14, 8),
    dirty: dirty,
  );

  group('NoteRepositoryImpl dengan SQLite asli', () {
    test('insert lalu fetch mengembalikan catatan yang tersimpan', () async {
      final inserted = await repository.insertNote(
        note(title: 'Belanja', body: 'susu'),
      );

      expect(inserted.failure, isNull);
      expect(inserted.note?.id, isNotNull);

      final fetched = await repository.fetchNotes();
      expect(fetched.failure, isNull);
      expect(fetched.notes, hasLength(1));
      expect(fetched.notes.single.title, 'Belanja');
      expect(fetched.notes.single.body, 'susu');
      expect(fetched.notes.single.dirty, isTrue);
    });

    test('getNote mengembalikan null bila id tidak ada', () async {
      final result = await repository.getNote(99);

      expect(result.failure, isNull);
      expect(result.note, isNull);
    });

    test('fetchNotes mengurutkan dari updated_at terbaru', () async {
      await repository.insertNote(
        note(title: 'Lama', updatedAt: DateTime(2026, 12, 1)),
      );
      await repository.insertNote(
        note(title: 'Baru', updatedAt: DateTime(2026, 12, 10)),
      );

      final fetched = await repository.fetchNotes();

      expect(fetched.notes.map((item) => item.title), ['Baru', 'Lama']);
    });

    test('updateNote menolak catatan tanpa id', () async {
      final result = await repository.updateNote(note(title: 'Tanpa id'));

      expect(result.ok, isFalse);
      expect(result.failure?.message, 'Catatan belum tersimpan di database');
    });

    test('updateNote mengubah baris yang ada', () async {
      final inserted = await repository.insertNote(note(title: 'Lama'));
      final id = inserted.note!.id;

      final updated = await repository.updateNote(
        note(id: id, title: 'Baru', body: 'isi baru', dirty: false),
      );
      final fetched = await repository.getNote(id!);

      expect(updated.ok, isTrue);
      expect(fetched.note?.title, 'Baru');
      expect(fetched.note?.body, 'isi baru');
      expect(fetched.note?.dirty, isFalse);
    });

    test('fetchDirty hanya antrean dirty, dari yang terlama', () async {
      final lama = await repository.insertNote(
        note(title: 'Lama', updatedAt: DateTime(2026, 12, 1)),
      );
      final bersih = await repository.insertNote(
        note(title: 'Bersih', dirty: false),
      );
      final baru = await repository.insertNote(
        note(title: 'Baru', updatedAt: DateTime(2026, 12, 10)),
      );

      final dirty = await repository.fetchDirty();

      expect(dirty.notes.map((item) => item.title), ['Lama', 'Baru']);
      expect(dirty.notes.map((item) => item.id), [
        lama.note!.id,
        baru.note!.id,
      ]);
      expect(dirty.notes.any((item) => item.id == bersih.note!.id), isFalse);
    });

    test('markSynced menandai bersih sehingga keluar dari antrean', () async {
      final inserted = await repository.insertNote(note(title: 'Kirim'));
      final id = inserted.note!.id!;

      final marked = await repository.markSynced(id);
      final dirty = await repository.fetchDirty();

      expect(marked.ok, isTrue);
      expect(dirty.notes, isEmpty);
    });

    test('deleteNote menghapus baris', () async {
      final inserted = await repository.insertNote(note(title: 'Hapus'));
      final id = inserted.note!.id!;

      final deleted = await repository.deleteNote(id);
      final fetched = await repository.getNote(id);

      expect(deleted.ok, isTrue);
      expect(fetched.note, isNull);
    });
  });

  group('NoteRepositoryImpl saat database gagal dibuka', () {
    NoteRepositoryImpl broken() =>
        NoteRepositoryImpl(() async => throw Exception('disk penuh'));

    test('semua operasi mengembalikan LocalFailure, bukan melempar', () async {
      final repo = broken();

      expect((await repo.fetchNotes()).failure, isA<LocalFailure>());
      expect(
        (await repo.fetchNotes()).failure?.message,
        contains('disk penuh'),
      );
      expect((await repo.getNote(1)).failure, isA<LocalFailure>());
      expect(
        (await repo.insertNote(note(title: 'x'))).failure,
        isA<LocalFailure>(),
      );
      expect(
        (await repo.updateNote(note(id: 1, title: 'x'))).failure,
        isA<LocalFailure>(),
      );
      expect((await repo.deleteNote(1)).failure, isA<LocalFailure>());
      expect((await repo.fetchDirty()).failure, isA<LocalFailure>());
      expect((await repo.markSynced(1)).failure, isA<LocalFailure>());
    });
  });
}
