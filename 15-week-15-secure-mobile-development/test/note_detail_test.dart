import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_week_15/core/failures.dart';
import 'package:mobile_week_15/features/notes/domain/entities/note.dart';
import 'package:mobile_week_15/features/notes/presentation/pages/note_detail_page.dart';
import 'package:mobile_week_15/features/notes/presentation/providers/notes_providers.dart';

import 'support/fake_note_repository.dart';

class _FailingGetNoteRepository extends FakeNoteRepository {
  @override
  Future<({Note? note, Failure? failure})> getNote(int id) async =>
      (note: null, failure: const LocalFailure('gagal baca detail'));
}

Note _note(int id) => Note(
  id: id,
  title: 'Belanja',
  body: 'susu',
  updatedAt: DateTime(2026, 12, 14),
  dirty: true,
);

Widget _app(FakeNoteRepository repo) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/note/1'),
            child: const Text('buka detail'),
          ),
        ),
      ),
      GoRoute(
        path: '/note/:id',
        builder: (_, state) => NoteDetailPage(
          noteId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  return ProviderScope(
    retry: (_, _) => null,
    overrides: [noteRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp.router(routerConfig: router),
  );
}

/// Buka halaman detail dari halaman daftar, supaya `pop()` punya tujuan.
Future<void> _openDetail(WidgetTester tester) async {
  await tester.tap(find.text('buka detail'));
  await tester.pumpAndSettle();
  expect(find.text('Detail catatan'), findsOneWidget);
}

void main() {
  group('halaman detail catatan', () {
    testWidgets('menampilkan judul, isi, dan badge belum tersinkron', (
      tester,
    ) async {
      await tester.pumpWidget(_app(FakeNoteRepository(items: [_note(1)])));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      expect(find.text('Belanja'), findsOneWidget);
      expect(find.text('susu'), findsOneWidget);
      expect(find.text('belum tersinkron'), findsOneWidget);
    });

    testWidgets('judul kosong ditolak dan halaman tetap terbuka', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_note(1)]);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.tap(find.byTooltip('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Judul catatan tidak boleh kosong'), findsOneWidget);
      expect(find.text('Detail catatan'), findsOneWidget);
      expect(repo.stored.single.title, 'Belanja');
    });

    testWidgets('kegagalan repository saat simpan tampil sebagai SnackBar', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_note(1)], failWrites: true);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      await tester.enterText(find.byType(TextField).first, 'Belanja mingguan');
      await tester.tap(find.byTooltip('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('database penuh'), findsOneWidget);
      expect(find.text('Detail catatan'), findsOneWidget);
      expect(repo.stored.single.title, 'Belanja');
    });

    testWidgets('menyimpan perubahan mengubah data lalu kembali ke daftar', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_note(1)]);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      await tester.enterText(find.byType(TextField).at(0), 'Belanja mingguan');
      await tester.enterText(find.byType(TextField).at(1), 'susu dan roti');
      await tester.tap(find.byTooltip('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('buka detail'), findsOneWidget);
      expect(find.text('Detail catatan'), findsNothing);
      expect(repo.stored.single.title, 'Belanja mingguan');
      expect(repo.stored.single.body, 'susu dan roti');
      expect(repo.stored.single.dirty, isTrue);
    });

    testWidgets('id yang tidak ada menampilkan pesan tidak ditemukan', (
      tester,
    ) async {
      await tester.pumpWidget(_app(FakeNoteRepository(items: [_note(1)])));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      GoRouter.of(tester.element(find.byType(NoteDetailPage))).go('/note/99');
      await tester.pumpAndSettle();

      expect(find.text('Catatan tidak ditemukan'), findsOneWidget);
      final saveButton = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.save),
          matching: find.byType(IconButton),
        ),
      );
      expect(saveButton.onPressed, isNull, reason: 'tombol simpan nonaktif');
    });

    testWidgets('tombol hapus menghapus catatan lalu kembali ke daftar', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_note(1)]);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      await tester.tap(find.byTooltip('Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('buka detail'), findsOneWidget);
      expect(find.text('Detail catatan'), findsNothing);
      expect(repo.stored, isEmpty);
    });

    testWidgets('hapus yang gagal menampilkan SnackBar dan tetap di detail', (
      tester,
    ) async {
      final repo = FakeNoteRepository(items: [_note(1)], failWrites: true);
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      await tester.tap(find.byTooltip('Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('database penuh'), findsOneWidget);
      expect(find.text('Detail catatan'), findsOneWidget);
      expect(repo.stored, hasLength(1));
    });

    testWidgets('gagal membaca catatan menampilkan pesan error di layar', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_FailingGetNoteRepository()));
      await tester.pumpAndSettle();
      await _openDetail(tester);

      expect(find.text('gagal baca detail'), findsOneWidget);
      expect(find.text('Belanja'), findsNothing);
    });
  });
}
