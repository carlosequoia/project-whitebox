import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/scheduler.dart';

/// Separate Flutter pipeline stages. Neither is a hardware GPU timer.
class FrameWindow {
  static const length = 180;
  final _ui = Int64List(length), _raster = Int64List(length);
  int _count = 0, _late = 0, _slow = 0;

  String? record(int ui, int raster) {
    _ui[_count] = ui;
    _raster[_count] = raster;
    if (ui > 16667 || raster > 16667) _late++;
    if (ui > 20000 || raster > 20000) _slow++;
    if (++_count < length) return null;
    final result =
        'CPU Explorer • $length frames • UI ${_stats(_ui)} • '
        'raster ${_stats(_raster)} • stage >16.67 ms $_late • >20 ms $_slow';
    _count = _late = _slow = 0;
    return result;
  }

  static String _stats(Int64List data) {
    data.sort();
    int total = 0;
    for (int i = 0; i < length; i++) {
      total += data[i];
    }
    String ms(num us) => (us / 1000).toStringAsFixed(2);
    String percentile(int p) => ms(data[(length * p / 100).ceil() - 1]);
    const mid = length ~/ 2;
    return 'avg ${ms(total / length)} ms, median ${ms((data[mid - 1] + data[mid]) / 2)}, '
        'p95 ${percentile(95)}, p99 ${percentile(99)}';
  }
}

void reportFrameTimes() {
  final window = FrameWindow();
  SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
    for (final frame in timings) {
      final report = window.record(
        frame.buildDuration.inMicroseconds,
        frame.rasterDuration.inMicroseconds,
      );
      if (report != null) debugPrint(report);
    }
  });
}
