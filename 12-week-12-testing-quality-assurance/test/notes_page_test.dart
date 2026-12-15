import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/features/notes/domain/entities/note.dart';
import 'package:mobile_week_12/features/notes/presentation/pages/notes_page.dart';
import 'package:mobile_week_12/features/notes/presentation/providers/notes_providers.dart';

import 'support/fake_note_repository.dart';

Widget _app(FakeNoteRepository repo) {
  return ProviderScope(
    // Riverpod 3 mencoba ulang provider yang gagal dengan timer. Untuk test
    // keadaan error, percobaan ulang itu dimatikan supaya pumpAndSettle tidak
    // menunggu timer yang tidak pernah selesai.
    retry: (_, _) => null,
    overrides: [noteRepositoryProvider.overrideWithValue(repo)],
    child: const MaterialApp(home: NotesPage()),
  );
}

Note _dirtyNote(int id, String title) =>
    Note(id: id, title: title, updatedAt: DateTime(2026, 12, 14), dirty: true);

Future<void> _openAddDialog(WidgetTester tester) async {
  await tester.tap(find.text('Tambah'));
  await tester.pumpAndSettle();
  expect(find.text('Catatan baru'), findsOneWidget);
}

Finder get _dialogField => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

void main() {
  group('halaman daftar catatan', () {
    testWidgets('menampilkan catatan awal dan jumlah belum sync', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(FakeNoteRepository(items: [_dirtyNote(1, 'Belanja')])),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belanja'), findsOneWidget);
      expect(find.text('1 belum sync'), findsOneWidget);
    });

    testWidgets('menampilkan pesan error saat database gagal dibaca', (
      tester,
    ) async {
      await tester.pumpWidget(_app(FakeNoteRepository(throwError: true)));
      await tester.pumpAndSettle();

      expect(find.textContaining('db locked'), findsOneWidget);
      expect(find.text('Belum ada catatan'), findsNothing);
    });

    testWidgets(
      'judul kosong di dialog tambah ditolak dan tidak menambah catatan',
      (tester) async {
        final repo = FakeNoteRepository(items: [_dirtyNote(1, 'Belanja')]);
        await tester.pumpWidget(_app(repo));
        await tester.pumpAndSettle();

        await _openAddDialog(tester);
        await tester.enterText(_dialogField, '   ');
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.text('Judul catatan tidak boleh kosong'), findsOneWidget);
        expect(
          repo.stored,
          hasLength(1),
          reason: 'repository tidak boleh disentuh',
        );
        expect(find.text('1 belum sync'), findsOneWidget);
      },
    );

    testWidgets('judul valid di dialog tambah menambah catatan ke daftar', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_dirtyNote(1, 'Belanja')]);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _openAddDialog(tester);
      await tester.enterText(_dialogField, 'Buku baru');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Buku baru'), findsOneWidget);
      expect(find.text('2 belum sync'), findsOneWidget);
      expect(repo.stored.map((note) => note.title), ['Belanja', 'Buku baru']);
    });

    testWidgets('kegagalan repository saat menyimpan tampil sebagai SnackBar', (
      tester,
    ) async {
      final repo = FakeNoteRepository(failWrites: true);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _openAddDialog(tester);
      await tester.enterText(_dialogField, 'Buku baru');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('database penuh'), findsOneWidget);
      expect(find.text('Buku baru'), findsNothing);
      expect(find.text('Belum ada catatan'), findsOneWidget);
    });

    testWidgets('dialog yang dibatalkan tidak menambah catatan', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_dirtyNote(1, 'Belanja')]);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _openAddDialog(tester);
      await tester.enterText(_dialogField, 'Tidak jadi');
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(find.text('Tidak jadi'), findsNothing);
      expect(repo.stored, hasLength(1));
    });
  });
}
