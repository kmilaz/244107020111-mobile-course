import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/failures.dart';
import '../../domain/repositories/ai_repository.dart';

/// Implementasi layanan AI memakai Gemini API.
///
/// Kunci disimpan di secure storage, tidak pernah di kode sumber maupun
/// SharedPreferences. Model dan endpoint ada di dua konstanta supaya mudah
/// diganti tanpa menyentuh logika lain.
class AiRepositoryImpl implements AiRepository {
  AiRepositoryImpl(this._dio, this._storage);

  final Dio _dio;
  final FlutterSecureStorage _storage;

  static const _keyName = 'ai_api_key';

  /// Nama model ada di satu tempat: cukup ganti baris ini bila Google
  /// mengganti nama model.
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/'
      'gemini-3.5-flash-lite:generateContent';

  @override
  Future<({bool hasKey, Failure? failure})> hasApiKey() async {
    final key = await _storage.read(key: _keyName);
    return (hasKey: key != null && key.isNotEmpty, failure: null);
  }

  @override
  Future<({bool ok, Failure? failure})> saveApiKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      return (
        ok: false,
        failure: const LocalFailure('API key tidak boleh kosong'),
      );
    }
    await _storage.write(key: _keyName, value: trimmed);
    return (ok: true, failure: null);
  }

  @override
  Future<({String? answer, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
  }) async {
    final apiKey = await _storage.read(key: _keyName);
    if (apiKey == null || apiKey.isEmpty) {
      return (
        answer: null,
        failure: const LocalFailure(
          'API key belum diatur. Buka ikon kunci di kanan atas untuk mengisinya.',
        ),
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint,
        queryParameters: {'key': apiKey},
        data: {
          'systemInstruction': {
            'parts': [
              {'text': systemPrompt},
            ],
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': question},
              ],
            },
          ],
          'generationConfig': {'maxOutputTokens': 220, 'temperature': 0.2},
        },
      );

      final text = parseGeminiText(response.data);
      if (text == null) {
        return (
          answer: null,
          failure: const NetworkFailure(
            'Balasan AI tidak bisa dibaca. Coba lagi.',
          ),
        );
      }
      return (answer: text, failure: null);
    } on DioException catch (error) {
      // Status dicatat di mode debug supaya masalah seperti nama model yang
      // sudah tidak ada bisa didiagnosis tanpa membuka kunci API.
      if (kDebugMode) {
        debugPrint(
          'AI error: ${error.type} status ${error.response?.statusCode}',
        );
        final body = error.response?.data;
        if (body != null) {
          debugPrint(
            'AI body: ${body.toString().substring(0, body.toString().length.clamp(0, 400))}',
          );
        }
      }
      return (answer: null, failure: mapDioError(error));
    }
  }
}

/// Menerjemahkan error jaringan menjadi pesan yang layak dibaca pengguna.
///
/// Dipisah sebagai fungsi murni supaya bisa diuji tanpa server.
Failure mapDioError(DioException error) {
  final status = error.response?.statusCode;
  if (status == 400 || status == 401 || status == 403) {
    return const LocalFailure(
      'API key ditolak. Periksa kembali kunci di menu kunci.',
    );
  }
  if (status == 429) {
    return const NetworkFailure(
      'Kuota layanan AI habis. Coba lagi beberapa saat.',
    );
  }
  if (status != null && status >= 500) {
    return const NetworkFailure('Layanan AI sedang sibuk. Coba lagi nanti.');
  }
  final timedOut =
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.connectionError;
  final socketFailed =
      error.type == DioExceptionType.unknown && error.error is SocketException;
  if (timedOut || socketFailed) {
    return const NetworkFailure(
      'Tidak bisa menghubungi layanan AI. Periksa jaringan lalu coba lagi.',
    );
  }
  return const NetworkFailure(
    'Permintaan ke layanan AI gagal. Coba lagi nanti.',
  );
}

/// Mengambil teks dari balasan Gemini. `null` bila bentuknya tidak dikenal,
/// sehingga pemanggil tidak perlu menebak struktur JSON.
String? parseGeminiText(Map<String, dynamic>? data) {
  final candidates = data?['candidates'];
  if (candidates is! List || candidates.isEmpty) return null;

  final content = (candidates.first as Map?)?['content'];
  final parts = (content as Map?)?['parts'];
  if (parts is! List || parts.isEmpty) return null;

  final text = (parts.first as Map?)?['text'];
  if (text is! String || text.trim().isEmpty) return null;
  return text.trim();
}
