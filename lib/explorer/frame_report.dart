import 'dart:typed_data';
import 'dart:ui' show AppLifecycleState, FramePhase, FrameTiming, VoidCallback;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/widgets.dart' show AppLifecycleListener, WidgetsBinding;

/// Flutter's stage durations, vsync-to-raster span and intervals between
/// submitted frames. These cannot measure GPU time or display presentation.
class FrameWindow {
  static const length = 180;
  final _ui = Float64List(length), _raster = Float64List(length);
  final _intervals = Float64List(length), _spans = Float64List(length);
  int _count = 0, _late = 0, _slow = 0;
  int _gaps = 0, _longGaps = 0, _slowGaps = 0, _spanCount = 0;
  int _peakCache = 0;
  int? _previous;

  String? recordTiming(FrameTiming frame) {
    final start = frame.timestampInMicroseconds(FramePhase.vsyncStart);
    final finish = frame.timestampInMicroseconds(FramePhase.rasterFinish);
    final bytes = frame.layerCacheBytes + frame.pictureCacheBytes;
    if (bytes > _peakCache) _peakCache = bytes;
    _spans[_spanCount++] = (finish - start).toDouble();
    return record(
      frame.timestampInMicroseconds(FramePhase.buildFinish) -
          frame.timestampInMicroseconds(FramePhase.buildStart),
      finish - frame.timestampInMicroseconds(FramePhase.rasterStart),
      vsyncMicros: start,
    );
  }

  String? record(int ui, int raster, {int? vsyncMicros}) {
    final last = _previous;
    _previous = vsyncMicros;
    if (last != null && vsyncMicros != null && vsyncMicros > last) {
      final interval = vsyncMicros - last;
      _intervals[_gaps++] = interval.toDouble();
      if (interval > 16667) _longGaps++;
      if (interval > 20000) _slowGaps++;
    }
    _ui[_count] = ui.toDouble();
    _raster[_count] = raster.toDouble();
    if (ui > 16667 || raster > 16667) _late++;
    if (ui > 20000 || raster > 20000) _slow++;
    if (++_count < length) return null;
    final result = StringBuffer(
      'CPU Explorer • $length frames • UI ${_stats(_ui, length)} • '
      'raster ${_stats(_raster, length)} • stage >16.67 ms $_late • >20 ms $_slow',
    );
    if (_gaps > 0) {
      result.write(
        ' • $_gaps vsync gaps ${_stats(_intervals, _gaps)}'
        ' • gap >16.67 ms $_longGaps • >20 ms $_slowGaps',
      );
    }
    if (_spanCount > 0) {
      result.write(
        ' • vsync to raster finish ${_stats(_spans, _spanCount)}'
        ' • peak Flutter raster cache $_peakCache bytes',
      );
    }
    reset();
    // Count the boundary gap exactly once during continuous sampling.
    _previous = vsyncMicros;
    return result.toString();
  }

  void reset() {
    _previous = null;
    _count = _late = _slow = _peakCache = 0;
    _gaps = _longGaps = _slowGaps = _spanCount = 0;
  }

  static String _stats(Float64List data, int count) {
    // Sort only once per report, excluding unused slots after a reset.
    Float64List.sublistView(data, 0, count).sort();
    double total = 0;
    for (int i = 0; i < count; i++) {
      total += data[i];
    }
    String ms(num us) => (us / 1000).toStringAsFixed(2);
    String percentile(int p) => ms(data[(count * p / 100).ceil() - 1]);
    final median = (data[(count - 1) ~/ 2] + data[count ~/ 2]) / 2;
    return 'avg ${ms(total / count)} ms, median ${ms(median)}, '
        'p95 ${percentile(95)}, p99 ${percentile(99)}';
  }
}

/// Install once for a profile-mode entry point. The returned callback
/// detaches both observers if the host tears down its measurement session.
VoidCallback reportFrameTimes({String label = 'Comparison'}) {
  final binding = WidgetsBinding.instance;
  final window = FrameWindow();
  bool active =
      binding.lifecycleState == null ||
      binding.lifecycleState == AppLifecycleState.resumed;
  int? cutoff;
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      active = state == AppLifecycleState.resumed;
      window.reset();
      // The engine can deliver older timings in a batch after resuming.
      cutoff = binding.currentSystemFrameTimeStamp.inMicroseconds;
    },
  );
  void collect(List<FrameTiming> timings) {
    if (!active) return;
    final previousFrame = cutoff;
    for (final frame in timings) {
      if (previousFrame != null &&
          frame.timestampInMicroseconds(FramePhase.buildStart) <=
              previousFrame) {
        continue;
      }
      final report = window.recordTiming(frame);
      if (report != null) debugPrint('$label • $report');
    }
  }

  binding.addTimingsCallback(collect);
  return () {
    binding.removeTimingsCallback(collect);
    listener.dispose();
  };
}
