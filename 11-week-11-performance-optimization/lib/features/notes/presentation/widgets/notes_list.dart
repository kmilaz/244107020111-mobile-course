import 'package:flutter/material.dart';

import '../../domain/entities/note.dart';
import 'note_tile.dart';

/// Daftar catatan yang sudah disaring, termasuk dua keadaan kosongnya.
///
/// Dipisah dari halaman supaya empty state bisa diuji tanpa database, tanpa
/// Riverpod, dan tanpa jaringan.
class NotesList extends StatelessWidget {
  const NotesList({
    super.key,
    required this.notes,
    required this.query,
    this.onOpen,
    this.onDelete,
  });

  final List<Note> notes;
  final String query;
  final void Function(Note note)? onOpen;
  final void Function(Note note)? onDelete;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) {
      final trimmed = query.trim();
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            trimmed.isEmpty
                ? 'Belum ada catatan'
                : 'Tidak ada catatan yang cocok dengan "$trimmed"',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // RepaintBoundary memisahkan daftar ini dari bagian lain halaman, sehingga
    // menggulir di sini tidak memaksa bagian bawah ikut di-raster ulang.
    // `itemExtent` memberi tinggi tetap supaya layout tidak mengukur setiap
    // item satu per satu.
    return RepaintBoundary(
      child: ListView.builder(
        itemExtent: 72,
        itemCount: notes.length,
        itemBuilder: (context, index) {
          final note = notes[index];
          return NoteTile(
            note: note,
            onTap: onOpen == null ? null : () => onOpen!(note),
            onDelete: onDelete == null ? null : () => onDelete!(note),
          );
        },
      ),
    );
  }
}
