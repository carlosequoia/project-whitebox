import 'dart:ui';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/frame_report.dart';

FrameTiming _frame(int start, {int cache = 0}) => FrameTiming(
  vsyncStart: start,
  buildStart: start + 500,
  buildFinish: start + 3500,
  rasterStart: start + 4000,
  rasterFinish: start + 12000,
  rasterFinishWallTime: start + 1000000,
  layerCacheBytes: cache,
  pictureCacheBytes: cache * 2,
);

void main() {
  test(
    'frame windows separate UI and raster tails and reset budget counts',
    () {
      final window = FrameWindow();
      for (int i = 0; i < 179; i++) {
        expect(window.record((i + 1) * 1000, 1000), isNull);
      }
      final text = window.record(180000, 30000);
      expect(
        text,
        contains('UI avg 90.50 ms, median 90.50, p95 171.00, p99 179.00'),
      );
      expect(text, contains('raster avg 1.16 ms, median 1.00'));
      expect(text, contains('>16.67 ms 164 • >20 ms 160'));
      for (int i = 0; i < 179; i++) {
        expect(window.record(9000, 8000), isNull);
      }
      expect(window.record(9000, 8000), contains('>16.67 ms 0 • >20 ms 0'));
    },
  );

  test('frame timestamps distinguish stages, elapsed span and pacing', () {
    final window = FrameWindow();
    var start = 0;
    String? report;
    for (var i = 0; i < FrameWindow.length; i++) {
      start += switch (i) {
        10 => 20000,
        20 => 20001,
        _ => 16667,
      };
      report = window.recordTiming(_frame(start, cache: i == 10 ? 128 : 0));
    }
    expect(report, contains('UI avg 3.00 ms'));
    expect(report, contains('raster avg 8.00 ms'));
    expect(report, contains('stage >16.67 ms 0 • >20 ms 0'));
    expect(
      report,
      contains(
        '179 vsync gaps avg 16.70 ms, median 16.67, p95 16.67, p99 20.00',
      ),
    );
    expect(report, contains('gap >16.67 ms 2 • >20 ms 1'));
    expect(report, contains('vsync to raster finish avg 12.00 ms'));
    expect(report, contains('peak Flutter raster cache 384 bytes'));
    for (var i = 0; i < FrameWindow.length; i++) {
      start += i == 0 ? 40000 : 8000;
      report = window.recordTiming(_frame(start));
    }
    expect(report, contains('180 vsync gaps avg 8.18 ms, median 8.00'));
    expect(report, contains('gap >16.67 ms 1 • >20 ms 1'));
    expect(report, contains('peak Flutter raster cache 0 bytes'));
  });

  test('reset discards partial samples and invalid intervals are skipped', () {
    final window = FrameWindow();
    window.recordTiming(_frame(0, cache: 30000));
    window.recordTiming(_frame(50000));
    window.reset();
    var start = 100000000;
    String? report;
    for (var i = 0; i < FrameWindow.length; i++) {
      start += i == 1
          ? 0
          : i == 2
          ? -1
          : 10000;
      report = window.recordTiming(_frame(start));
    }
    expect(report, contains('177 vsync gaps avg 10.00 ms'));
    expect(report, contains('gap >16.67 ms 0 • >20 ms 0'));
    expect(report, contains('peak Flutter raster cache 0 bytes'));
  });

  testWidgets(
    'profile reporting skips suspension, discards stale frames and detaches',
    (tester) async {
      final binding = tester.binding;
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null && message.startsWith('Test entry')) {
          messages.add(message);
        }
      };
      addTearDown(() => debugPrint = original);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final stop = reportFrameTimes(label: 'Test entry');
      final report = binding.platformDispatcher.onReportTimings!;
      final start = binding.currentSystemFrameTimeStamp.inMicroseconds;
      report([_frame(start)]);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      report(
        List.generate(FrameWindow.length, (i) => _frame(start + i * 30000)),
      );
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      report([_frame(start - 100000)]);
      report(
        List.generate(FrameWindow.length - 1, (i) => _frame(start + i * 10000)),
      );
      expect(messages, isEmpty);
      report([_frame(start + (FrameWindow.length - 1) * 10000)]);
      expect(messages.single, contains('179 vsync gaps avg 10.00 ms'));
      stop();
      binding.platformDispatcher.onReportTimings?.call(
        List.generate(FrameWindow.length, (i) => _frame(start + i * 12000)),
      );
      expect(messages, hasLength(1));
    },
  );
}
