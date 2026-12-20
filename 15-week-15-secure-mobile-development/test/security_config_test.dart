import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pemeriksaan konfigurasi Android yang menjadi kontrol keamanan.
///
/// Test membaca berkas sumber langsung supaya perubahan yang membuka kembali
/// backup atau cleartext langsung ketahuan di CI.
void main() {
  late String manifest;
  late String extractionRules;

  setUp(() {
    manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    extractionRules = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();
  });

  group('AndroidManifest', () {
    test('backup dan transfer data dimatikan', () {
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:fullBackupContent="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
    });

    test('cleartext HTTP ditolak', () {
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, isNot(contains('android:usesCleartextTraffic="true"')));
    });

    test('hanya MainActivity yang menjadi launcher', () {
      expect(manifest, contains('android:name=".MainActivity"'));
      expect(
        RegExp(r'android:exported="true"').allMatches(manifest).length,
        1,
        reason: 'satu activity launcher saja yang diekspor',
      );
    });
  });

  group('data_extraction_rules', () {
    const domains = ['root', 'file', 'database', 'sharedpref', 'external'];

    test('semua domain dikecualikan dari backup cloud', () {
      final cloud = extractionRules
          .split('<cloud-backup>')
          .last
          .split('</cloud-backup>')
          .first;
      for (final domain in domains) {
        expect(
          cloud,
          contains('<exclude domain="$domain" path="." />'),
          reason: 'domain $domain harus dikecualikan',
        );
      }
    });

    test('semua domain dikecualikan dari transfer perangkat', () {
      final transfer = extractionRules
          .split('<device-transfer>')
          .last
          .split('</device-transfer>')
          .first;
      for (final domain in domains) {
        expect(
          transfer,
          contains('<exclude domain="$domain" path="." />'),
          reason: 'domain $domain harus dikecualikan',
        );
      }
    });
  });
}
