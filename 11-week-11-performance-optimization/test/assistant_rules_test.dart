import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_11/core/failures.dart';
import 'package:mobile_week_11/features/assistant/data/repositories/ai_repository_impl.dart';
import 'package:mobile_week_11/features/assistant/domain/assistant_rules.dart';

void main() {
  group('normalizeQuestion', () {
    test('menolak pertanyaan kosong atau hanya spasi', () {
      expect(normalizeQuestion('').failure, isA<LocalFailure>());
      expect(normalizeQuestion('   ').failure, isA<LocalFailure>());
    });

    test('menolak pertanyaan melebihi batas panjang', () {
      final long = 'a' * (maxQuestionLength + 1);

      final result = normalizeQuestion(long);

      expect(result.question, isNull);
      expect(result.failure?.message, contains('$maxQuestionLength'));
    });

    test('menolak NIK, nomor telepon, dan email', () {
      expect(normalizeQuestion('NIK saya 3517012345678901').failure, isNotNull);
      expect(normalizeQuestion('hubungi 0812-3456-7890').failure, isNotNull);
      expect(normalizeQuestion('email budi@kampus.ac.id').failure, isNotNull);
    });

    test('menerima pertanyaan biasa dan men-trim spasi', () {
      final result = normalizeQuestion('  Apa isi catatan belanja?  ');

      expect(result.failure, isNull);
      expect(result.question, 'Apa isi catatan belanja?');
    });

    test('tanggal dan tahun pendek tidak dianggap data pribadi', () {
      expect(normalizeQuestion('jadwal ujian 13/12/2026').failure, isNull);
      expect(normalizeQuestion('catatan tahun 2026').failure, isNull);
    });
  });

  group('kuota harian', () {
    test('masih boleh selama di bawah batas', () {
      expect(canAsk(usedToday: dailyQuestionLimit - 1), isTrue);
    });

    test('ditolak tepat pada batas', () {
      expect(canAsk(usedToday: dailyQuestionLimit), isFalse);
      expect(canAsk(usedToday: dailyQuestionLimit + 5), isFalse);
    });
  });

  group('canRetryFailure', () {
    test(
      'kuota tidak ditawari coba lagi karena tidak akan berhasil hari ini',
      () {
        expect(canRetryFailure(const QuotaFailure('habis')), isFalse);
      },
    );

    test('jaringan dan kunci yang perlu diperbaiki boleh diulang', () {
      expect(canRetryFailure(const NetworkFailure('putus')), isTrue);
      expect(canRetryFailure(const LocalFailure('kunci ditolak')), isTrue);
    });

    test('tanpa kegagalan tidak ada tombol coba lagi', () {
      expect(canRetryFailure(null), isFalse);
    });
  });

  group('system prompt', () {
    test('memuat bahasa dan larangan data pribadi', () {
      final prompt = buildSystemPrompt();

      expect(prompt, contains('Bahasa Indonesia'));
      expect(prompt, contains('NIK'));
      expect(prompt, contains('nomor telepon'));
    });
  });

  group('parseGeminiText', () {
    test('mengambil teks dari bentuk balasan yang benar', () {
      final data = {
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': '  Catatan belanja berisi susu.  '},
              ],
            },
          },
        ],
      };

      expect(parseGeminiText(data), 'Catatan belanja berisi susu.');
    });

    test('mengembalikan null untuk bentuk yang tidak dikenal', () {
      expect(parseGeminiText(null), isNull);
      expect(parseGeminiText({'candidates': []}), isNull);
      expect(
        parseGeminiText({
          'candidates': [{}],
        }),
        isNull,
      );
      expect(
        parseGeminiText({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '   '},
                ],
              },
            },
          ],
        }),
        isNull,
      );
    });
  });

  group('mapDioError', () {
    DioException withStatus(int status) => DioException(
      requestOptions: RequestOptions(path: '/'),
      response: Response<dynamic>(
        requestOptions: RequestOptions(path: '/'),
        statusCode: status,
      ),
    );

    test('kunci ditolak menjadi pesan yang menyebut API key', () {
      final failure = mapDioError(withStatus(403));

      expect(failure, isA<LocalFailure>());
      expect(failure.message, contains('API key'));
    });

    test('kuota layanan dan server sibuk menjadi kegagalan jaringan', () {
      expect(mapDioError(withStatus(429)), isA<NetworkFailure>());
      expect(mapDioError(withStatus(503)), isA<NetworkFailure>());
    });

    test('timeout menjadi pesan jaringan', () {
      final failure = mapDioError(
        DioException(
          requestOptions: RequestOptions(path: '/'),
          type: DioExceptionType.connectionTimeout,
        ),
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.message, contains('jaringan'));
    });
  });
}
