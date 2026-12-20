import '../../../core/failures.dart';

/// Batas panjang pertanyaan. Menjaga biaya per request tetap kecil dan
/// mencegah pengguna menempelkan dokumen panjang tanpa sadar.
const int maxQuestionLength = 500;

/// Kuota harian per perangkat. Bukan pengaman sempurna — pengguna bisa
/// menghapus data aplikasi — tetapi cukup untuk mencegah pemakaian tak sengaja.
const int dailyQuestionLimit = 20;

/// System prompt: persona, bahasa, panjang jawaban, dan batas privasi.
///
/// Ditulis di domain, bukan di UI, karena ini bagian dari aturan pemakaian AI:
/// siapa pun yang memanggil `AskAssistant` mendapat batas yang sama.
String buildSystemPrompt() =>
    'Kamu asisten catatan kampus. Jawab dalam Bahasa Indonesia, maksimal 3 '
    'kalimat. Gunakan hanya informasi dari pertanyaan pengguna. Jangan meminta '
    'atau mengulang NIK, nomor telepon, alamat, atau data pribadi lain. Bila '
    'pertanyaan di luar topik catatan dan jadwal kampus, katakan singkat bahwa '
    'kamu tidak mengetahuinya.';

/// Aturan input sebelum menyentuh jaringan.
///
/// Mengembalikan pertanyaan yang sudah di-trim, atau `Failure` bila ditolak.
/// Data pribadi ditolak di sini, bukan dikirim lalu disensor: yang tidak pernah
/// dikirim tidak bisa bocor.
({String? question, Failure? failure}) normalizeQuestion(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return (
      question: null,
      failure: const LocalFailure('Pertanyaan tidak boleh kosong'),
    );
  }
  if (trimmed.length > maxQuestionLength) {
    return (
      question: null,
      failure: const LocalFailure(
        'Pertanyaan terlalu panjang, maksimal $maxQuestionLength karakter',
      ),
    );
  }
  if (containsPersonalData(trimmed)) {
    return (
      question: null,
      failure: const LocalFailure(
        'Pertanyaan berisi data pribadi. Hapus NIK, nomor telepon, atau email '
        'sebelum dikirim.',
      ),
    );
  }
  return (question: trimmed, failure: null);
}

/// Mendeteksi nomor panjang dan email. Sengaja dibuat longgar: lebih baik
/// menolak satu pertanyaan sah daripada mengirim nomor identitas ke cloud.
bool containsPersonalData(String text) {
  final longNumber = RegExp(r'\d[\d\s-]{7,}\d');
  final email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');
  return longNumber.hasMatch(text) || email.hasMatch(text);
}

/// Kuota dihitung di domain supaya bisa diuji tanpa penyimpanan.
bool canAsk({required int usedToday}) => usedToday < dailyQuestionLimit;

/// Apakah mengulang pertanyaan yang sama masuk akal untuk kegagalan ini?
///
/// Kuota tidak bisa ditembus dengan mencoba lagi hari ini, jadi tombol coba
/// lagi tidak ditampilkan. Kegagalan jaringan dan kunci yang perlu diperbaiki
/// tetap boleh diulang.
bool canRetryFailure(Failure? failure) {
  if (failure == null || failure is QuotaFailure) return false;
  return true;
}
