import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_10/core/failures.dart';
import 'package:mobile_week_10/features/assistant/domain/repositories/ai_repository.dart';
import 'package:mobile_week_10/features/assistant/presentation/providers/assistant_providers.dart';

class _RecordingAiRepository implements AiRepository {
  int calls = 0;

  @override
  Future<({String? answer, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
  }) async {
    calls++;
    return (answer: 'jawaban palsu', failure: null);
  }

  @override
  Future<({bool hasKey, Failure? failure})> hasApiKey() async =>
      (hasKey: true, failure: null);

  @override
  Future<({bool ok, Failure? failure})> saveApiKey(String key) async =>
      (ok: true, failure: null);
}

void main() {
  test(
    'pertanyaan berisi data pribadi ditolak tanpa menyentuh riwayat',
    () async {
      final repository = _RecordingAiRepository();
      final container = ProviderContainer(
        overrides: [aiRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final failure = await container
          .read(assistantProvider.notifier)
          .send('NIK saya 3517012345678901');

      expect(failure, isA<LocalFailure>());
      expect(failure?.message, contains('data pribadi'));
      expect(repository.calls, 0, reason: 'tidak boleh ada request ke AI');
      expect(
        container.read(assistantProvider).messages,
        isEmpty,
        reason: 'teks yang ditolak tidak boleh tersimpan di layar',
      );
    },
  );

  test('pertanyaan kosong ditolak tanpa menambah bubble', () async {
    final repository = _RecordingAiRepository();
    final container = ProviderContainer(
      overrides: [aiRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final failure = await container
        .read(assistantProvider.notifier)
        .send('   ');

    expect(failure, isA<LocalFailure>());
    expect(container.read(assistantProvider).messages, isEmpty);
    expect(repository.calls, 0);
  });
}
