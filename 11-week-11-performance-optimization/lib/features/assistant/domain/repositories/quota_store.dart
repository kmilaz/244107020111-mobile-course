import '../../../../core/failures.dart';

/// Kontrak pencatat kuota harian.
///
/// Diletakkan di domain sebagai kontrak supaya use case tidak bergantung pada
/// SharedPreferences; implementasinya ada di layer data.
abstract class QuotaStore {
  /// Menambah satu pemakaian bila masih di bawah batas, atau mengembalikan
  /// `Failure` bila kuota habis.
  Future<({bool ok, Failure? failure})> consume();

  Future<int> usedToday();
}
