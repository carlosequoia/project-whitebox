import 'dart:math';
import 'dart:typed_data';

import 'workload.dart';

/// A dimensionless activity visualization. The weights and cooling rate are
/// illustrative. Each tick is computed once, so seeking never changes history.
class HeatTrace {
  static const l3 = 12, fabric = 14, controller = 15, _stride = 16;
  final Float32List _samples;
  final int _last;

  HeatTrace(WorkloadRun run)
    : _last = run.frames.length - 1,
      _samples = Float32List(run.frames.length * _stride) {
    for (int t = 0; t <= _last; t++) {
      final frame = run.frames[t];
      for (int c = 0; c < 12; c++) {
        final core = frame.cores[c];
        final activity = switch (core.activity) {
          Activity.active => 1.0,
          Activity.memory => .20,
          Activity.dependency => .32,
          Activity.idle => 0.0,
        };
        final die = c ~/ 6;
        final nearby = frame.l3[die] / 24;
        _store(t, c, .95 * activity + .05 * nearby);
      }
      for (int d = 0; d < 2; d++) {
        _store(t, l3 + d, frame.l3[d] / 8);
      }
      _store(t, fabric, (frame.reads + frame.returns) / 6);
      _store(t, controller, frame.io / 8);
    }
    // Start live playback at the steady state of a repeating workload.
    // A seek across the loop boundary then has the same heat as playback.
    if (run.paired) {
      final retained = pow(.76, _last + 1);
      for (int zone = 0; zone < _stride; zone++) {
        var carry = at(_last, zone) / (1 - retained);
        for (int t = 0; t <= _last; t++) {
          carry *= .76;
          _samples[t * _stride + zone] += carry;
        }
      }
    }
  }

  void _store(int tick, int zone, double input) {
    final i = tick * _stride + zone;
    final previous = tick == 0 ? 0.0 : _samples[i - _stride];
    _samples[i] = previous * .76 + min(1.0, input) * .24;
  }

  double at(int tick, int zone) => _samples[tick * _stride + zone];

  double sample(WorkloadClock clock, int zone) {
    final tick = clock.index;
    final now = at(tick, zone);
    if (tick == _last && !clock.run.paired) return now;
    final next = tick == _last ? 0 : tick + 1;
    return now + (at(next, zone) - now) * (clock.position - tick);
  }

  String band(int tick, int zone) {
    final value = at(tick, zone);
    return value < .2
        ? 'cool'
        : value < .5
        ? 'mild'
        : value < .75
        ? 'warm'
        : 'hot';
  }
}
