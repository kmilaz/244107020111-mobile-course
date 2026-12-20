import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_14/core/failures.dart';
import 'package:mobile_week_14/features/preferences/data/repositories/preferences_repository_impl.dart';
import 'package:mobile_week_14/features/preferences/domain/repositories/preferences_repository.dart';
import 'package:mobile_week_14/features/preferences/presentation/pages/settings_page.dart';
import 'package:mobile_week_14/features/preferences/presentation/providers/preferences_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePreferencesRepository implements PreferencesRepository {
  _FakePreferencesRepository({
    this.dark = false,
    this.opened = '2026-12-14T08:30:00.000',
  });

  bool dark;
  String? opened;
  bool failRead = false;
  bool failWrite = false;
  int writes = 0;

  @override
  Future<({bool value, Failure? failure})> darkMode() async {
    if (failRead) {
      return (value: false, failure: const LocalFailure('gagal baca tema'));
    }
    return (value: dark, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> setDarkMode(bool value) async {
    if (failWrite) {
      return (ok: false, failure: const LocalFailure('gagal simpan tema'));
    }
    writes++;
    dark = value;
    return (ok: true, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> markOpenedNow() async {
    opened = '2026-12-14T09:00:00.000';
    return (ok: true, failure: null);
  }

  @override
  Future<({String? value, Failure? failure})> lastOpened() async {
    if (failRead) {
      return (value: null, failure: const LocalFailure('gagal baca waktu'));
    }
    return (value: opened, failure: null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PreferencesRepositoryImpl dengan SharedPreferences tiruan', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('tema default false lalu tersimpan setelah diubah', () async {
      final repo = PreferencesRepositoryImpl();

      expect((await repo.darkMode()).value, isFalse);
      expect((await repo.setDarkMode(true)).ok, isTrue);
      expect((await repo.darkMode()).value, isTrue);
    });

    test('markOpenedNow lalu lastOpened mengembalikan stempel', () async {
      final repo = PreferencesRepositoryImpl();

      expect((await repo.markOpenedNow()).ok, isTrue);
      final opened = await repo.lastOpened();

      expect(opened.failure, isNull);
      expect(DateTime.tryParse(opened.value ?? ''), isNotNull);
    });

    test(
      'nilai tema bertipe salah dikembalikan sebagai LocalFailure',
      () async {
        SharedPreferences.setMockInitialValues({'dark_mode': 'bukan bool'});

        final result = await PreferencesRepositoryImpl().darkMode();

        expect(result.value, isFalse);
        expect(result.failure, isA<LocalFailure>());
        expect(result.failure?.message, contains('Gagal membaca tema'));
      },
    );

    test('kegagalan platform menjadi LocalFailure di semua operasi', () async {
      final repo = PreferencesRepositoryImpl(
        openPrefs: () async => throw Exception('prefs rusak'),
      );

      expect(
        (await repo.darkMode()).failure?.message,
        contains('Gagal membaca tema'),
      );
      expect(
        (await repo.setDarkMode(true)).failure?.message,
        contains('Gagal menyimpan tema'),
      );
      expect(
        (await repo.markOpenedNow()).failure?.message,
        contains('Gagal mencatat waktu buka'),
      );
      expect(
        (await repo.lastOpened()).failure?.message,
        contains('Gagal membaca waktu buka'),
      );
    });
  });

  group('DarkModeNotifier', () {
    test(
      'build membaca nilai awal dan toggle menyimpan kebalikannya',
      () async {
        final fake = _FakePreferencesRepository(dark: false);
        final container = ProviderContainer(
          overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
        );
        addTearDown(container.dispose);

        expect(await container.read(darkModeProvider.future), isFalse);

        await container.read(darkModeProvider.notifier).toggle();
        expect(container.read(darkModeProvider).value, isTrue);
        expect(fake.dark, isTrue);

        await container.read(darkModeProvider.notifier).toggle();
        expect(container.read(darkModeProvider).value, isFalse);
      },
    );

    test('gagal simpan menjadi AsyncError, bukan nilai baru', () async {
      final fake = _FakePreferencesRepository()..failWrite = true;
      final container = ProviderContainer(
        overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);
      await container.read(darkModeProvider.future);

      await container.read(darkModeProvider.notifier).toggle();

      expect(container.read(darkModeProvider).hasError, isTrue);
      expect(
        container.read(darkModeProvider).error?.toString(),
        'gagal simpan tema',
      );
      expect(fake.dark, isFalse);
    });
  });

  group('SettingsPage', () {
    testWidgets('menampilkan tema dan waktu terakhir dibuka', (tester) async {
      final fake = _FakePreferencesRepository(dark: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Tema gelap'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      expect(find.text('14/12/2026 8:30'), findsOneWidget);
    });

    testWidgets('menggeser sakelar memanggil setDarkMode', (tester) async {
      final fake = _FakePreferencesRepository(dark: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(fake.dark, isTrue);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
    });

    testWidgets('waktu kosong ditampilkan sebagai belum tercatat', (
      tester,
    ) async {
      final fake = _FakePreferencesRepository(opened: null);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('belum tercatat'), findsOneWidget);
    });

    testWidgets('tombol masukan beta mencatat event dan konfirmasi', (
      tester,
    ) async {
      final logs = <String>[];
      final original = debugPrint;
      final fake = _FakePreferencesRepository();
      try {
        debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [preferencesRepositoryProvider.overrideWithValue(fake)],
            child: const MaterialApp(home: SettingsPage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Kirim masukan beta'));
        await tester.pumpAndSettle();

        expect(
          find.text('Masukan beta tercatat di log perangkat'),
          findsOneWidget,
        );
      } finally {
        // debugPrint diperiksa framework setelah test selesai, jadi pulihkan
        // sebelum test body keluar.
        debugPrint = original;
      }

      expect(
        logs.where(
          (line) =>
              line ==
              '[TELEMETRY] event=beta_feedback_sent screen_name=settings '
                  'app=0.3.0+3',
        ),
        hasLength(1),
      );
    });
  });
}
