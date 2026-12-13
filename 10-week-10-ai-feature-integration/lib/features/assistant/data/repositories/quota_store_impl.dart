import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/failures.dart';
import '../../domain/assistant_rules.dart';
import '../../domain/repositories/quota_store.dart';

/// Kuota harian disimpan di SharedPreferences: cukup untuk mencegah pemakaian
/// tak sengaja, dan tidak menyimpan data pribadi apa pun.
///
/// Catatan jujur: pengguna yang menghapus data aplikasi akan mengembalikan
/// kuota. Pengaman yang tahan manipulasi harus berada di backend.
class QuotaStoreImpl implements QuotaStore {
  QuotaStoreImpl(this._prefs);

  final SharedPreferences _prefs;

  static const _dateKey = 'ai_quota_date';
  static const _countKey = 'ai_quota_count';

  @override
  Future<({bool ok, Failure? failure})> consume() async {
    final used = await usedToday();
    if (!canAsk(usedToday: used)) {
      return (
        ok: false,
        failure: const LocalFailure(
          'Kuota harian habis ($dailyQuestionLimit pertanyaan). Coba lagi besok.',
        ),
      );
    }
    await _prefs.setString(_dateKey, _today());
    await _prefs.setInt(_countKey, used + 1);
    return (ok: true, failure: null);
  }

  @override
  Future<int> usedToday() async {
    if (_prefs.getString(_dateKey) != _today()) return 0;
    return _prefs.getInt(_countKey) ?? 0;
  }

  String _today() => DateTime.now().toIso8601String().substring(0, 10);
}
