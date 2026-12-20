import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/core/failures.dart';
import 'package:mobile_week_12/features/assistant/domain/repositories/ai_repository.dart';
import 'package:mobile_week_12/features/assistant/presentation/pages/assistant_page.dart';
import 'package:mobile_week_12/features/assistant/presentation/providers/assistant_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAiRepository implements AiRepository {
  _FakeAiRepository({this.answer = 'jawaban palsu'});

  String answer;
  Failure? askFailure;
  Failure? saveFailure;
  bool hasKeyValue = true;
  String? savedKey;
  String? lastSystemPrompt;
  String? lastQuestion;
  int calls = 0;

  @override
  Future<({String? answer, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
  }) async {
    calls++;
    lastSystemPrompt = systemPrompt;
    lastQuestion = question;
    if (askFailure != null) return (answer: null, failure: askFailure);
    return (answer: answer, failure: null);
  }

  @override
  Future<({bool hasKey, Failure? failure})> hasApiKey() async =>
      (hasKey: hasKeyValue, failure: null);

  @override
  Future<({bool ok, Failure? failure})> saveApiKey(String key) async {
    savedKey = key;
    if (saveFailure != null) return (ok: false, failure: saveFailure);
    return (ok: true, failure: null);
  }
}

Widget _page(_FakeAiRepository repository) => ProviderScope(
  overrides: [aiRepositoryProvider.overrideWithValue(repository)],
  child: const MaterialApp(home: AssistantPage()),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AssistantPage', () {
    testWidgets('layar kosong menampilkan petunjuk dan batas kuota', (
      tester,
    ) async {
      await tester.pumpWidget(_page(_FakeAiRepository()));

      expect(find.text('Asisten catatan'), findsOneWidget);
      expect(find.text('Tanya sesuatu tentang catatanmu.'), findsOneWidget);
      expect(
        find.textContaining('Maksimal 20 pertanyaan per hari'),
        findsOneWidget,
      );
    });

    testWidgets('mengirim pertanyaan menampilkan bubble pengguna dan jawaban', (
      tester,
    ) async {
      final repo = _FakeAiRepository(answer: 'Catatanmu berisi belanja.');
      await tester.pumpWidget(_page(repo));

      await tester.enterText(find.byType(TextField), '  Apa isi catatanku?  ');
      await tester.tap(find.byTooltip('Kirim'));
      await tester.pumpAndSettle();

      expect(find.text('Apa isi catatanku?'), findsOneWidget);
      expect(find.text('Catatanmu berisi belanja.'), findsOneWidget);
      expect(repo.lastQuestion, 'Apa isi catatanku?');
      expect(repo.lastSystemPrompt, contains('asisten catatan kampus'));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
    });

    testWidgets(
      'data pribadi ditolak di atas kolom input dan teks dikembalikan',
      (tester) async {
        final repo = _FakeAiRepository();
        await tester.pumpWidget(_page(repo));

        await tester.enterText(
          find.byType(TextField),
          'NIK saya 3517012345678901',
        );
        await tester.tap(find.byTooltip('Kirim'));
        await tester.pumpAndSettle();

        expect(find.textContaining('berisi data pribadi'), findsOneWidget);
        expect(find.text('NIK saya 3517012345678901'), findsOneWidget);
        expect(repo.calls, 0);
        expect(find.text('Coba lagi'), findsNothing);
      },
    );

    testWidgets('kegagalan jaringan menawarkan Coba lagi yang mengulang', (
      tester,
    ) async {
      final repo = _FakeAiRepository()
        ..askFailure = const NetworkFailure('putus');
      await tester.pumpWidget(_page(repo));

      await tester.enterText(find.byType(TextField), 'Apa isi catatanku?');
      await tester.tap(find.byTooltip('Kirim'));
      await tester.pumpAndSettle();

      expect(find.text('putus'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);

      repo
        ..askFailure = null
        ..answer = 'sudah tersambung';
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(find.text('sudah tersambung'), findsOneWidget);
      expect(find.text('Coba lagi'), findsNothing);
      expect(repo.calls, 2);
      expect(
        find.text('Apa isi catatanku?'),
        findsOneWidget,
        reason: 'pengguna tidak mendapat bubble ganda',
      );
    });

    testWidgets('kuota habis tidak menawarkan tombol Coba lagi', (
      tester,
    ) async {
      final repo = _FakeAiRepository()
        ..askFailure = const QuotaFailure('Kuota harian habis');
      await tester.pumpWidget(_page(repo));

      await tester.enterText(find.byType(TextField), 'Apa isi catatanku?');
      await tester.tap(find.byTooltip('Kirim'));
      await tester.pumpAndSettle();

      expect(find.text('Kuota harian habis'), findsOneWidget);
      expect(find.text('Coba lagi'), findsNothing);
    });

    testWidgets('dialog kunci menyimpan API key dan menampilkan snackbar', (
      tester,
    ) async {
      final repo = _FakeAiRepository();
      await tester.pumpWidget(_page(repo));

      await tester.tap(find.byTooltip('Atur API key'));
      await tester.pumpAndSettle();
      expect(find.text('API key Gemini'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'kunci-rahasia',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(repo.savedKey, 'kunci-rahasia');
      expect(find.text('API key tersimpan'), findsOneWidget);
    });

    testWidgets('kegagalan menyimpan kunci tampil sebagai snackbar', (
      tester,
    ) async {
      final repo = _FakeAiRepository()
        ..saveFailure = const LocalFailure('API key tidak boleh kosong');
      await tester.pumpWidget(_page(repo));

      await tester.tap(find.byTooltip('Atur API key'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('API key tidak boleh kosong'), findsOneWidget);
    });
  });

  group('AssistantNotifier', () {
    ProviderContainer containerWith(_FakeAiRepository repo) {
      final container = ProviderContainer(
        overrides: [aiRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('send menyimpan bubble pengguna dan jawaban', () async {
      final repo = _FakeAiRepository(answer: 'jawaban');
      final container = containerWith(repo);

      final failure = await container
          .read(assistantProvider.notifier)
          .send('halo');

      expect(failure, isNull);
      final messages = container.read(assistantProvider).messages;
      expect(messages.map((message) => message.text), ['halo', 'jawaban']);
      expect(container.read(assistantProvider).sending, isFalse);
    });

    test('saveKey, hasKey, dan usedToday meneruskan ke implementasi', () async {
      final repo = _FakeAiRepository()..hasKeyValue = false;
      final container = containerWith(repo);
      final notifier = container.read(assistantProvider.notifier);

      expect(await notifier.hasKey(), isFalse);
      expect(await notifier.saveKey('baru'), isNull);
      expect(repo.savedKey, 'baru');
      expect(await notifier.usedToday(), 0);

      repo.saveFailure = const LocalFailure('ditolak');
      expect((await notifier.saveKey('x'))?.message, 'ditolak');
    });
  });
}
