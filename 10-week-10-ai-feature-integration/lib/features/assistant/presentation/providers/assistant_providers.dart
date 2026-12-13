import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/failures.dart';
import '../../data/repositories/ai_repository_impl.dart';
import '../../data/repositories/quota_store_impl.dart';
import '../../domain/assistant_rules.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_repository.dart';
import '../../domain/usecases/ask_assistant.dart';

/// Satu-satunya tempat implementasi konkret dipasang. Di test, provider ini
/// di-override dengan repository palsu sehingga tidak ada panggilan jaringan.
final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  return AiRepositoryImpl(dio, const FlutterSecureStorage());
});

class AssistantState {
  const AssistantState({this.messages = const [], this.sending = false});

  final List<ChatMessage> messages;
  final bool sending;

  AssistantState copyWith({List<ChatMessage>? messages, bool? sending}) =>
      AssistantState(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
      );
}

final assistantProvider = NotifierProvider<AssistantNotifier, AssistantState>(
  AssistantNotifier.new,
);

class AssistantNotifier extends Notifier<AssistantState> {
  @override
  AssistantState build() => const AssistantState();

  /// Mengirim satu pertanyaan.
  ///
  /// Pertanyaan divalidasi lebih dulu. Bila ditolak (kosong, terlalu panjang,
  /// atau berisi data pribadi), teks pengguna **tidak** dimasukkan ke riwayat —
  /// supaya data sensitif tidak tersimpan di layar maupun di log.
  Future<void> send(String raw) async {
    if (state.sending) return;

    final normalized = normalizeQuestion(raw);
    final question = normalized.question;
    if (question == null) {
      _appendError(normalized.failure!.message);
      return;
    }

    state = state.copyWith(
      sending: true,
      messages: [
        ...state.messages,
        ChatMessage(role: ChatRole.user, text: question),
      ],
    );

    await _ask(question);
  }

  /// Mengulang pertanyaan terakhir tanpa menambah bubble pengguna baru.
  Future<void> retryLast() async {
    if (state.sending) return;
    final lastUser = state.messages.lastWhere(
      (message) => message.role == ChatRole.user,
      orElse: () => const ChatMessage(role: ChatRole.user, text: ''),
    );
    if (lastUser.text.isEmpty) return;

    final messages = [...state.messages];
    if (messages.isNotEmpty && messages.last.isError) messages.removeLast();
    state = AssistantState(messages: messages, sending: true);

    await _ask(lastUser.text);
  }

  Future<void> _ask(String question) async {
    final prefs = await SharedPreferences.getInstance();
    final ask = AskAssistant(
      ref.read(aiRepositoryProvider),
      QuotaStoreImpl(prefs),
    );
    final result = await ask(question);

    final reply = result.failure != null
        ? ChatMessage(
            role: ChatRole.assistant,
            text: result.failure!.message,
            isError: true,
          )
        : ChatMessage(role: ChatRole.assistant, text: result.answer ?? '');

    state = AssistantState(messages: [...state.messages, reply]);
  }

  Future<Failure?> saveKey(String key) async {
    final result = await ref.read(aiRepositoryProvider).saveApiKey(key);
    return result.failure;
  }

  Future<bool> hasKey() async {
    final result = await ref.read(aiRepositoryProvider).hasApiKey();
    return result.hasKey;
  }

  Future<int> usedToday() async {
    final prefs = await SharedPreferences.getInstance();
    return QuotaStoreImpl(prefs).usedToday();
  }

  void _appendError(String message) {
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(role: ChatRole.assistant, text: message, isError: true),
      ],
    );
  }
}
