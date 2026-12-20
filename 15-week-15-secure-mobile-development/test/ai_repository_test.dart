import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_15/core/failures.dart';
import 'package:mobile_week_15/features/assistant/data/repositories/ai_repository_impl.dart';
import 'package:mobile_week_15/features/assistant/data/repositories/quota_store_impl.dart';
import 'package:mobile_week_15/features/assistant/domain/assistant_rules.dart';
import 'package:mobile_week_15/features/assistant/presentation/providers/assistant_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastOptions = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _body(Object data, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

Map<String, dynamic> _geminiAnswer(String text) => {
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': text},
        ],
      },
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Implementasi mencetak detail error saat mode debug; di test output itu
  // hanya mengotori laporan, jadi dibisukan selama file ini berjalan.
  final originalDebugPrint = debugPrint;
  setUpAll(() => debugPrint = (_, {wrapWidth}) {});
  tearDownAll(() => debugPrint = originalDebugPrint);

  late Map<String, String> secureValues;
  late _FakeAdapter adapter;
  late AiRepositoryImpl repository;
  late Dio dio;

  void installAdapter(Future<ResponseBody> Function(RequestOptions) handler) {
    adapter = _FakeAdapter(handler);
    dio = Dio(BaseOptions(baseUrl: 'https://ai.test'))
      ..httpClientAdapter = adapter;
    repository = AiRepositoryImpl(dio, const FlutterSecureStorage());
  }

  setUp(() {
    secureValues = {};
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      secureValues,
    );
    installAdapter((_) async => _body(_geminiAnswer('tanpa panggilan')));
  });

  group('AiRepositoryImpl', () {
    test('hasApiKey false saat kosong, true setelah kunci disimpan', () async {
      expect((await repository.hasApiKey()).hasKey, isFalse);

      final saved = await repository.saveApiKey('  kunci-rahasia  ');

      expect(saved.ok, isTrue);
      expect((await repository.hasApiKey()).hasKey, isTrue);
      expect(secureValues.values.single, 'kunci-rahasia', reason: 'di-trim');
    });

    test('kunci kosong ditolak tanpa menulis storage', () async {
      final result = await repository.saveApiKey('   ');

      expect(result.ok, isFalse);
      expect(result.failure?.message, 'API key tidak boleh kosong');
      expect(secureValues, isEmpty);
    });

    test('ask tanpa kunci gagal lokal tanpa memanggil jaringan', () async {
      final result = await repository.ask(
        systemPrompt: 'sistem',
        question: 'halo',
      );

      expect(result.answer, isNull);
      expect(result.failure, isA<LocalFailure>());
      expect(result.failure?.message, contains('API key belum diatur'));
      expect(adapter.lastOptions, isNull);
    });

    test(
      'ask mengirim system prompt, pertanyaan, dan kunci lewat query',
      () async {
        await repository.saveApiKey('kunci-rahasia');
        installAdapter(
          (_) async => _body(_geminiAnswer('  Ini jawabannya.  ')),
        );

        final result = await repository.ask(
          systemPrompt: 'prompt sistem',
          question: 'Apa isi catatanku?',
        );

        expect(result.failure, isNull);
        expect(result.answer, 'Ini jawabannya.');
        final options = adapter.lastOptions!;
        expect(
          options.uri.path,
          contains('gemini-3.5-flash-lite:generateContent'),
        );
        expect(options.queryParameters['key'], 'kunci-rahasia');
        final body = options.data as Map<String, dynamic>;
        expect((body['systemInstruction'] as Map)['parts'], [
          {'text': 'prompt sistem'},
        ]);
        expect(((body['contents'] as List).first as Map)['parts'], [
          {'text': 'Apa isi catatanku?'},
        ]);
        expect(body['generationConfig'], {
          'maxOutputTokens': 220,
          'temperature': 0.2,
        });
      },
    );

    test('balasan tanpa teks menjadi pesan tidak bisa dibaca', () async {
      await repository.saveApiKey('kunci');
      installAdapter((_) async => _body({'candidates': []}));

      final result = await repository.ask(systemPrompt: 's', question: 'q');

      expect(result.answer, isNull);
      expect(
        result.failure?.message,
        'Balasan AI tidak bisa dibaca. Coba lagi.',
      );
    });

    test('status 401 menjadi pesan kunci ditolak', () async {
      await repository.saveApiKey('kunci-salah');
      installAdapter(
        (_) async => _body({
          'error': {'message': 'unauthorized'},
        }, 401),
      );

      final result = await repository.ask(systemPrompt: 's', question: 'q');

      expect(result.failure, isA<LocalFailure>());
      expect(
        result.failure?.message,
        'API key ditolak. Periksa kembali kunci di menu kunci.',
      );
    });

    test('isi respons error tidak ikut dicatat di log', () async {
      await repository.saveApiKey('kunci');
      installAdapter(
        (_) async => _body({
          'error': {'message': 'rahasia-pengguna-123'},
        }, 401),
      );
      final logs = <String>[];
      final previous = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      try {
        await repository.ask(systemPrompt: 's', question: 'q');
      } finally {
        debugPrint = previous;
      }

      expect(
        logs.where(
          (line) => line.contains('AI error:') && line.contains('401'),
        ),
        isNotEmpty,
        reason: 'jenis dan status error tetap boleh dicatat',
      );
      expect(
        logs.where((line) => line.contains('rahasia-pengguna-123')),
        isEmpty,
        reason: 'isi respons tidak boleh masuk log',
      );
      expect(logs.where((line) => line.contains('AI body:')), isEmpty);
    });

    test(
      'API key hanya ditulis ke secure storage, bukan SharedPreferences',
      () async {
        SharedPreferences.setMockInitialValues({});

        await repository.saveApiKey('kunci-rahasia-sekali');

        final prefs = await SharedPreferences.getInstance();
        for (final key in prefs.getKeys()) {
          expect('${prefs.get(key)}', isNot(contains('kunci-rahasia-sekali')));
        }
        expect(secureValues.values, contains('kunci-rahasia-sekali'));
      },
    );

    test('status 429 dan 503 dipetakan ke pesan yang berbeda', () async {
      await repository.saveApiKey('kunci');
      installAdapter((_) async => _body({'error': 'limit'}, 429));
      final limited = await repository.ask(systemPrompt: 's', question: 'q');
      expect(
        limited.failure?.message,
        'Kuota layanan AI habis. Coba lagi beberapa saat.',
      );

      installAdapter((_) async => _body({'error': 'down'}, 503));
      final busy = await repository.ask(systemPrompt: 's', question: 'q');
      expect(
        busy.failure?.message,
        'Layanan AI sedang sibuk. Coba lagi nanti.',
      );
    });

    test('koneksi gagal menjadi pesan periksa jaringan', () async {
      await repository.saveApiKey('kunci');
      final types = [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      ];
      for (final type in types) {
        installAdapter(
          (options) async =>
              throw DioException(requestOptions: options, type: type),
        );

        final result = await repository.ask(systemPrompt: 's', question: 'q');

        expect(result.failure, isA<NetworkFailure>(), reason: '$type');
        expect(
          result.failure?.message,
          'Tidak bisa menghubungi layanan AI. Periksa jaringan lalu coba lagi.',
          reason: '$type',
        );
      }
    });
  });

  group('QuotaStoreImpl', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('consume menambah pemakaian hari ini', () async {
      final prefs = await SharedPreferences.getInstance();
      final store = QuotaStoreImpl(prefs);

      expect(await store.usedToday(), 0);
      expect((await store.consume()).ok, isTrue);
      expect((await store.consume()).ok, isTrue);
      expect(await store.usedToday(), 2);
    });

    test('consume ditolak saat kuota harian sudah habis', () async {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        'ai_quota_date': today,
        'ai_quota_count': dailyQuestionLimit,
      });
      final prefs = await SharedPreferences.getInstance();

      final result = await QuotaStoreImpl(prefs).consume();

      expect(result.ok, isFalse);
      expect(result.failure, isA<QuotaFailure>());
      expect(result.failure?.message, contains('Kuota harian habis'));
    });

    test('hitungan dari hari lain diabaikan', () async {
      SharedPreferences.setMockInitialValues({
        'ai_quota_date': '2020-01-01',
        'ai_quota_count': 15,
      });
      final prefs = await SharedPreferences.getInstance();

      expect(await QuotaStoreImpl(prefs).usedToday(), 0);
    });
  });

  group('aiRepositoryProvider', () {
    test('tanpa override memasang AiRepositoryImpl dengan Dio', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final repository = container.read(aiRepositoryProvider);

      expect(repository, isA<AiRepositoryImpl>());
    });
  });
}
