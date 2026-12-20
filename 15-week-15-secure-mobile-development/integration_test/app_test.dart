import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_week_15/data/local/db.dart';
import 'package:mobile_week_15/main.dart' as app;

/// Menunggu sampai [finder] menemukan sesuatu, tanpa `pumpAndSettle`.
///
/// Bagian posts memakai indikator loading dan jaringan, sehingga animasi bisa
/// berjalan lama. `pump` manual menghindari batas waktu `pumpAndSettle`.
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 200));
  }
  fail('Tidak menemukan $finder dalam $timeout');
}

/// Menunggu sampai [finder] tidak menemukan apa pun.
Future<void> _pumpUntilGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (finder.evaluate().isEmpty) return;
    await tester.pump(const Duration(milliseconds: 200));
  }
  fail('$finder masih ada setelah $timeout');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pengguna dapat menambah catatan dan melihatnya di daftar', (
    tester,
  ) async {
    await app.main();
    final db = await openNotesDb();

    // Sisa catatan uji dari percobaan yang gagal dibersihkan supaya database
    // emulator tidak menumpuk.
    await db.delete(
      'notes',
      where: 'title LIKE ?',
      whereArgs: ['Uji integrasi%'],
    );

    final judul = 'Uji integrasi ${DateTime.now().millisecondsSinceEpoch}';
    try {
      final tombolTambah = find.text('Tambah');
      await _pumpUntil(tester, tombolTambah);

      await tester.tap(tombolTambah);
      await _pumpUntil(tester, find.text('Catatan baru'));

      final kolomDialog = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(kolomDialog, judul);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Simpan'));
      await _pumpUntilGone(tester, find.text('Catatan baru'));
      await _pumpUntil(tester, find.text(judul));

      expect(find.text(judul), findsOneWidget);
      expect(find.text('Catatan baru'), findsNothing);

      // Bersihkan catatan uji lewat tombol hapus di barisnya sendiri.
      final baris = find.ancestor(
        of: find.text(judul),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(of: baris, matching: find.byIcon(Icons.delete_outline)),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline) &&
          find.text(judul).evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text(judul), findsNothing);
    } finally {
      // Jaring pengaman bila langkah UI gagal sebelum sempat menghapus sendiri.
      await db.delete('notes', where: 'title = ?', whereArgs: [judul]);
    }
  });
}
