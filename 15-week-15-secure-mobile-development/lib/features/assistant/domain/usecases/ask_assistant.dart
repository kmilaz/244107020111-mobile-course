import '../../../../core/failures.dart';
import '../assistant_rules.dart';
import '../repositories/ai_repository.dart';
import '../repositories/quota_store.dart';

/// Aturan bertanya ke asisten AI.
///
/// Tiga hal terjadi di sini, dan ketiganya harus sama untuk semua UI:
/// 1. pertanyaan divalidasi (tidak kosong, tidak terlalu panjang, tanpa data
///    pribadi);
/// 2. kuota harian dipotong lebih dulu, supaya request yang ditolak kuota tidak
///    pernah menyentuh jaringan;
/// 3. system prompt selalu ditambahkan, sehingga batas privasi tidak bisa
///    dilupakan pemanggil.
class AskAssistant {
  const AskAssistant(this._repository, this._quota);

  final AiRepository _repository;
  final QuotaStore _quota;

  Future<({String? answer, Failure? failure})> call(String rawQuestion) async {
    final normalized = normalizeQuestion(rawQuestion);
    final question = normalized.question;
    if (question == null) return (answer: null, failure: normalized.failure);

    final quota = await _quota.consume();
    if (quota.failure != null) return (answer: null, failure: quota.failure);

    return _repository.ask(
      systemPrompt: buildSystemPrompt(),
      question: question,
    );
  }
}
