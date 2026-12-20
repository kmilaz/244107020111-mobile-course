import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_14/main.dart' as app;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      {},
    );
    final path = p.join(await getDatabasesPath(), 'offline_notes.db');
    if (await databaseExists(path)) await deleteDatabase(path);
  });

  test('startPerfProbeIfNeeded menghormati flag enabled', () {
    expect(() => app.startPerfProbeIfNeeded(enabled: false), returnsNormally);
    expect(() => app.startPerfProbeIfNeeded(enabled: true), returnsNormally);
  });

  testWidgets('main() menjalankan aplikasi dan membuka halaman daftar', (
    tester,
  ) async {
    await app.main();
    await tester.pump();

    expect(find.text('Offline Notes'), findsOneWidget);
    expect(find.text('Cari judul catatan'), findsOneWidget);

    // Lepas pohon aplikasi supaya provider dan timer jaringan tidak tersisa.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 35));
  });
}
