/// Satu pesan pada percakapan asisten.
///
/// `isError` dipakai supaya UI bisa membedakan jawaban AI dari pesan kegagalan
/// (mis. kuota habis atau API key ditolak) tanpa memeriksa teksnya.
/// `canRetry` hanya bernilai benar bila mengulang pertanyaan yang sama masuk
/// akal — bukan untuk penolakan yang akan gagal lagi.
enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.isError = false,
    this.canRetry = false,
  });

  final ChatRole role;
  final String text;
  final bool isError;
  final bool canRetry;
}
