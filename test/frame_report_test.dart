import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/frame_report.dart';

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
}
