import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Summarize profile builds without logging or sorting on every frame.
void reportFrameTimes() {
  const window = 180;
  int frames = 0, build = 0, raster = 0, overBudget = 0;
  SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
    for (final frame in timings) {
      final ui = frame.buildDuration.inMicroseconds;
      final gpu = frame.rasterDuration.inMicroseconds;
      build += ui;
      raster += gpu;
      if (ui > 16667 || gpu > 16667) overBudget++;
      if (++frames == window) {
        debugPrint(
          'CPU Explorer • $window frames • '
          'UI ${(build / window / 1000).toStringAsFixed(2)} ms avg • '
          'raster ${(raster / window / 1000).toStringAsFixed(2)} ms avg • '
          '$overBudget frames with a stage over 16.67 ms',
        );
        frames = build = raster = overBudget = 0;
      }
    }
  });
}
