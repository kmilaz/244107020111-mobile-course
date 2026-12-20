import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/core/perf_probe.dart';

/// Frame buatan dengan build + raster = totalSpan, dalam milidetik.
FrameTiming _frame({required double buildMs, required double rasterMs}) {
  const start = 1000000;
  int us(double ms) => (ms * 1000).round();
  final buildFinish = start + us(buildMs);
  final rasterFinish = start + us(buildMs + rasterMs);
  return FrameTiming(
    vsyncStart: start,
    buildStart: start,
    buildFinish: buildFinish,
    rasterStart: buildFinish,
    rasterFinish: rasterFinish,
    rasterFinishWallTime: rasterFinish,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('start mendaftarkan callback tanpa memerlukan frame', () {
    final probe = PerfProbe();

    expect(probe.start, returnsNormally);
  });

  test('satu jendela memberi jank, persentil, lalu jendela berikutnya', () {
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    addTearDown(() => debugPrint = original);

    final probe = PerfProbe(windowSize: 2, label: 'UJI');

    probe.onTimings([
      _frame(buildMs: 4, rasterMs: 16), // total 20 ms → jank
      _frame(buildMs: 2, rasterMs: 6), // total 8 ms → tidak jank
    ]);

    expect(logs, hasLength(1));
    expect(
      logs.single,
      '[UJI] window=1 frames=2 jank=1 (50.0%) total_p50=20.00ms '
      'total_p90=20.00ms total_p99=20.00ms build_p90=4.00ms '
      'raster_p90=16.00ms',
    );

    probe.onTimings([
      _frame(buildMs: 1, rasterMs: 2),
      _frame(buildMs: 1, rasterMs: 2),
    ]);

    expect(logs, hasLength(2));
    expect(logs.last, contains('window=2 frames=2 jank=0 (0.0%)'));
  });
}
