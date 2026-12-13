import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/assistant_rules.dart';
import '../../domain/entities/chat_message.dart';
import '../providers/assistant_providers.dart';

/// Layar percakapan dengan asisten AI.
///
/// Halaman ini hanya mengurus tampilan dan input. Validasi pertanyaan, kuota,
/// dan pemanggilan API ada di domain dan data.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _controller = TextEditingController();

  /// Controller dialog kunci hidup selama halaman ini hidup.
  ///
  /// Kalau dibuat di dalam `_openKeyDialog` lalu langsung di-dispose setelah
  /// `showDialog` selesai, `TextField` masih mendengarkannya selama animasi
  /// tutup dan Flutter gagal dengan `_dependents.isEmpty`.
  final _keyController = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(assistantProvider);
    final hasError = state.messages.isNotEmpty && state.messages.last.isError;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten catatan'),
        actions: [
          IconButton(
            tooltip: 'Atur API key',
            icon: const Icon(Icons.key),
            onPressed: _openKeyDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: state.messages.isEmpty
                ? const _EmptyAssistant()
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: state.messages.length,
                    itemBuilder: (context, index) => _Bubble(
                      message: state.messages[index],
                      onRetry: index == state.messages.length - 1 && hasError
                          ? () =>
                                ref.read(assistantProvider.notifier).retryLast()
                          : null,
                    ),
                  ),
          ),
          if (state.sending) const LinearProgressIndicator(minHeight: 2),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Tanya tentang catatanmu',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Kirim',
                    onPressed: state.sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text;
    _controller.clear();
    await ref.read(assistantProvider.notifier).send(text);
  }

  Future<void> _openKeyDialog() async {
    final messenger = ScaffoldMessenger.of(context);
    _keyController.clear();
    final key = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('API key Gemini'),
        content: TextField(
          controller: _keyController,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            hintText: 'Tempel API key di sini',
            helperText: 'Disimpan di secure storage, bukan di kode sumber.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _keyController.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (key == null) return;

    final failure = await ref.read(assistantProvider.notifier).saveKey(key);
    messenger.showSnackBar(
      SnackBar(content: Text(failure?.message ?? 'API key tersimpan')),
    );
  }
}

class _EmptyAssistant extends StatelessWidget {
  const _EmptyAssistant();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Tanya sesuatu tentang catatanmu.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Maksimal $dailyQuestionLimit pertanyaan per hari. NIK, nomor '
              'telepon, dan email tidak dikirim ke layanan AI.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, this.onRetry});

  final ChatMessage message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final scheme = Theme.of(context).colorScheme;

    final background = message.isError
        ? scheme.errorContainer
        : isUser
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;

    final foreground = message.isError
        ? scheme.onErrorContainer
        : isUser
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text, style: TextStyle(color: foreground)),
            if (onRetry != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onRetry,
                  child: const Text('Coba lagi'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
