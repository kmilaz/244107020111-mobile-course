import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_10/features/notes/domain/entities/note.dart';
import 'package:mobile_week_10/features/notes/domain/note_search.dart';

Note _note(String title) =>
    Note(title: title, updatedAt: DateTime(2026, 12, 13));

void main() {
  final notes = [
    _note('Belanja bulanan'),
    _note('belanja sayur'),
    _note('Rapat kampus'),
  ];

  group('filterNotesByTitle', () {
    test('mengabaikan huruf besar dan kecil', () {
      expect(filterNotesByTitle(notes, 'belanja'), hasLength(2));
      expect(filterNotesByTitle(notes, 'BELANJA'), hasLength(2));
    });

    test('mengabaikan spasi di awal dan akhir query', () {
      expect(filterNotesByTitle(notes, '  rapat  '), hasLength(1));
    });

    test('query tanpa hasil mengembalikan daftar kosong', () {
      expect(filterNotesByTitle(notes, 'zzz-tak-ada'), isEmpty);
    });

    test('query kosong atau hanya spasi mengembalikan semua catatan', () {
      expect(filterNotesByTitle(notes, ''), hasLength(3));
      expect(filterNotesByTitle(notes, '   '), hasLength(3));
    });
  });
}
