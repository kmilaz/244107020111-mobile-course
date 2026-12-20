import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_15/core/telemetry.dart';

void main() {
  test('event hanya mencatat parameter yang diizinkan', () {
    final logs = <String>[];
    final telemetry = Telemetry(
      print: (message, {wrapWidth}) => logs.add(message ?? ''),
    );

    telemetry.event(
      'beta_feedback_sent',
      params: const {
        'screen_name': 'settings',
        'email': 'a@b.com',
        'token': 'rahasia',
      },
    );

    expect(
      logs.single,
      '[TELEMETRY] event=beta_feedback_sent screen_name=settings app=0.3.1+4',
    );
    expect(logs.single, isNot(contains('email=')));
    expect(logs.single, isNot(contains('rahasia')));
  });

  test('error hanya mencatat tipe tanpa pesan atau stack trace', () {
    final logs = <String>[];
    final telemetry = Telemetry(
      print: (message, {wrapWidth}) => logs.add(message ?? ''),
    );

    telemetry.error(StateError('isi catatan pribadi'), StackTrace.current);

    expect(logs.single, '[TELEMETRY] error=StateError app=0.3.1+4');
    expect(logs.single, isNot(contains('pribadi')));
    expect(logs.single, isNot(contains('telemetry_test')));
  });

  test('installErrorHandlers meneruskan error ke handler sebelumnya', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final logs = <String>[];
    final previousDebug = debugPrint;
    final previousFlutter = FlutterError.onError;
    final previousPlatform = PlatformDispatcher.instance.onError;
    var forwarded = 0;

    FlutterError.onError = (details) => forwarded++;
    PlatformDispatcher.instance.onError = (error, stack) {
      forwarded++;
      return true;
    };
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    addTearDown(() {
      debugPrint = previousDebug;
      FlutterError.onError = previousFlutter;
      PlatformDispatcher.instance.onError = previousPlatform;
    });

    Telemetry.installErrorHandlers();
    FlutterError.onError!(FlutterErrorDetails(exception: StateError('x')));
    final handled = PlatformDispatcher.instance.onError!(
      ArgumentError('y'),
      StackTrace.current,
    );

    expect(forwarded, 2);
    expect(handled, isTrue);
    expect(
      logs.where((line) => line == '[TELEMETRY] error=StateError app=0.3.1+4'),
      hasLength(1),
    );
    expect(
      logs.where(
        (line) => line == '[TELEMETRY] error=ArgumentError app=0.3.1+4',
      ),
      hasLength(1),
    );
  });
}
