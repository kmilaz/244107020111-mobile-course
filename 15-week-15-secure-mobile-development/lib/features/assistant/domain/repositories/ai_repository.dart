import '../../../../core/failures.dart';

/// Kontrak layanan AI. Implementasinya memakai HTTP dan secure storage; domain
/// hanya tahu bentuk hasil dan kegagalan yang mungkin terjadi.
abstract class AiRepository {
  /// Mengirim pertanyaan ke model. `answer` null bila gagal.
  Future<({String? answer, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
  });

  Future<({bool hasKey, Failure? failure})> hasApiKey();

  Future<({bool ok, Failure? failure})> saveApiKey(String key);
}
