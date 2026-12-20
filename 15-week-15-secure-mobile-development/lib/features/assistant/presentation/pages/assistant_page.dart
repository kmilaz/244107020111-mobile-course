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

  /// Pesan penolakan validasi. Ditampilkan di atas kolom input, bukan sebagai
  /// SnackBar, karena SnackBar menutupi kolom input saat keyboard terbuka
  /// sehingga teks yang dikembalikan untuk diperbaiki tidak terlihat.
  String? _validationError;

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
                    itemBuilder: (context, index) {
                      final message = state.messages[index];
                      final isLast = index == state.messages.length - 1;
                      return _Bubble(
                        message: message,
                        onRetry: isLast && message.canRetry
                            ? () => ref
                                  .read(assistantProvider.notifier)
                                  .retryLast()
                            : null,
                      );
                    },
                  ),
          ),
          if (state.sending) const LinearProgressIndicator(minHeight: 2),
          if (_validationError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                _validationError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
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
                      onChanged: (_) {
                        if (_validationError != null) {
                          setState(() => _validationError = null);
                        }
                      },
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
    if (_validationError != null) setState(() => _validationError = null);

    final failure = await ref.read(assistantProvider.notifier).send(text);
    if (!mounted || failure == null) return;

    // Penolakan validasi tidak masuk riwayat: teks dikembalikan ke kolom input
    // supaya pengguna bisa memperbaikinya, dan alasannya tampil tepat di atas
    // kolom itu.
    setState(() {
      _controller.text = text;
      _validationError = failure.message;
    });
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
