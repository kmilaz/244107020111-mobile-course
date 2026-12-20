import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/features/notes/domain/entities/note.dart';
import 'package:mobile_week_12/features/notes/presentation/widgets/notes_list.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('empty state pencarian menyebut query yang tidak cocok', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const NotesList(notes: [], query: 'zzz')));

    expect(find.textContaining('Tidak ada catatan yang cocok'), findsOneWidget);
    expect(find.textContaining('zzz'), findsOneWidget);
  });

  testWidgets('daftar kosong tanpa query memakai pesan biasa', (tester) async {
    await tester.pumpWidget(_wrap(const NotesList(notes: [], query: '')));

    expect(find.text('Belum ada catatan'), findsOneWidget);
  });

  testWidgets('menampilkan judul catatan yang cocok', (tester) async {
    final notes = [Note(title: 'Belanja', updatedAt: DateTime(2026, 12, 13))];

    await tester.pumpWidget(_wrap(NotesList(notes: notes, query: 'belanja')));

    expect(find.text('Belanja'), findsOneWidget);
  });

  testWidgets('baris catatan menampilkan isi bila ada', (tester) async {
    final notes = [
      Note(title: 'Belanja', body: 'susu', updatedAt: DateTime(2026, 12, 13)),
    ];

    await tester.pumpWidget(_wrap(NotesList(notes: notes, query: '')));

    expect(find.text('susu'), findsOneWidget);
    expect(find.text('13/12 0:00'), findsNothing);
  });
}
