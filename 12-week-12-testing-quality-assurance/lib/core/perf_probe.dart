import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Pengukur waktu frame memakai `FrameTiming` milik Flutter.
///
/// `dumpsys gfxinfo` Android tidak mencatat frame Flutter (hasilnya selalu 0),
/// jadi pengukuran dilakukan di dalam aplikasi. Probe ini hanya aktif di mode
/// profile/release, dan mencetak satu ringkasan setiap [_windowSize] frame:
/// persentil build, raster, dan total, beserta jumlah frame jank (> 16,7 ms).
class PerfProbe {
  PerfProbe({this.windowSize = 120, this.label = 'PERF'});

  final int windowSize;
  final String label;

  final List<double> _build = [];
  final List<double> _raster = [];
  final List<double> _total = [];
  int _jank = 0;
  int _windows = 0;

  void start() {
    SchedulerBinding.instance.addTimingsCallback(onTimings);
  }

  /// Dipanggil SchedulerBinding setiap ada laporan frame. Publik supaya test
  /// bisa memberi `FrameTiming` buatan tanpa menunggu mesin.
  @visibleForTesting
  void onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final buildMs = timing.buildDuration.inMicroseconds / 1000;
      final rasterMs = timing.rasterDuration.inMicroseconds / 1000;
      final totalMs = timing.totalSpan.inMicroseconds / 1000;

      _build.add(buildMs);
      _raster.add(rasterMs);
      _total.add(totalMs);
      if (totalMs > 16.7) _jank++;
    }

    if (_total.length >= windowSize) {
      _report();
      _build.clear();
      _raster.clear();
      _total.clear();
      _jank = 0;
    }
  }

  void _report() {
    _windows++;
    final total = List<double>.from(_total)..sort();
    final build = List<double>.from(_build)..sort();
    final raster = List<double>.from(_raster)..sort();

    debugPrint(
      '[$label] window=$_windows frames=${total.length} '
      'jank=$_jank (${(_jank / total.length * 100).toStringAsFixed(1)}%) '
      'total_p50=${_pct(total, 50).toStringAsFixed(2)}ms '
      'total_p90=${_pct(total, 90).toStringAsFixed(2)}ms '
      'total_p99=${_pct(total, 99).toStringAsFixed(2)}ms '
      'build_p90=${_pct(build, 90).toStringAsFixed(2)}ms '
      'raster_p90=${_pct(raster, 90).toStringAsFixed(2)}ms',
    );
  }

  double _pct(List<double> sorted, int percentile) {
    if (sorted.isEmpty) return 0;
    final index = ((percentile / 100) * (sorted.length - 1)).round();
    return sorted[index];
  }
}
