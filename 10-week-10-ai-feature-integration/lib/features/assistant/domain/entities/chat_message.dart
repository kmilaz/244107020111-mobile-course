/// Satu pesan pada percakapan asisten.
///
/// `isError` dipakai supaya UI bisa membedakan jawaban AI dari pesan kegagalan
/// (mis. kuota habis atau API key ditolak) tanpa memeriksa teksnya.
enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.isError = false,
  });

  final ChatRole role;
  final String text;
  final bool isError;
}
