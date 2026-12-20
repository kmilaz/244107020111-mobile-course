import 'package:flutter/foundation.dart';

/// Pencatat event dan error untuk masa beta.
///
/// Pengganti lokal Analytics/Crashlytics selama project Firebase belum
/// tersedia: menulis satu baris terstruktur ke log perangkat dan tidak
/// mengirim apa pun ke jaringan. Parameter yang boleh dicatat dibatasi daftar
/// putih supaya data pribadi tidak ikut terbawa tanpa sengaja.
class Telemetry {
  Telemetry({DebugPrintCallback? print}) : _print = print ?? debugPrint;

  final DebugPrintCallback _print;

  /// Versi kandidat rilis; dicatat di setiap baris agar log bisa dipetakan ke
  /// artefak yang diuji.
  static const appVersion = '0.3.0+3';

  /// Hanya nama layar yang boleh dicatat sebagai parameter.
  static const allowedParamKeys = {'screen_name'};

  void event(String name, {Map<String, String> params = const {}}) {
    final safe = <String, String>{
      for (final entry in params.entries)
        if (allowedParamKeys.contains(entry.key)) entry.key: entry.value,
    };
    final suffix = safe.entries.map((e) => '${e.key}=${e.value}').join(' ');
    _print(
      '[TELEMETRY] event=$name${suffix.isEmpty ? '' : ' $suffix'} '
      'app=$appVersion',
    );
  }

  /// Hanya jenis error yang dicatat; pesan dan stack trace tidak ditulis supaya
  /// isi catatan pengguna tidak bocor ke log.
  void error(Object error, StackTrace stack) {
    _print('[TELEMETRY] error=${error.runtimeType} app=$appVersion');
  }

  /// Memasang handler global tanpa menelan handler sebelumnya supaya error tetap
  /// ditangani framework atau test seperti biasa.
  static void installErrorHandlers() {
    final telemetry = Telemetry();
    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      telemetry.error(details.exception, details.stack ?? StackTrace.current);
      previousFlutterError?.call(details);
    };
    final previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      telemetry.error(error, stack);
      return previousPlatformError?.call(error, stack) ?? false;
    };
  }
}
