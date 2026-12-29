import 'dart:math';

import 'workload.dart';

enum ClockLimit {
  idle('Idle'),
  boost('Boost available'),
  power('Power limited'),
  heat('Heat limited');

  const ClockLimit(this.label);
  final String label;
}

typedef PowerSample = ({
  double demand,
  double clock,
  double power,
  double heat,
  ClockLimit limit,
});

/// A dimensionless experiment driven by a fixed activity trace. Constants
/// are teaching choices, not fitted power curves or processor limits.
class PowerStudy {
  PowerStudy(WorkloadRun run, {required this.budget, required this.cooling}) {
    var heat = 0.0;
    for (final frame in run.frames) {
      final demand = (frame.runningThreads + .18 * frame.waitingThreads) / 24;
      // Shared budget. Higher clocks cost progressively more in this model.
      final cap = demand == 0 ? 1.0 : sqrt(budget / demand);
      final thermal = (1.0 - max(0.0, heat - .55) * 1.45).clamp(.35, 1.0);
      final clock = demand == 0 ? 0.0 : min(cap, thermal);
      final power = demand * clock * clock;
      final limit = demand == 0
          ? ClockLimit.idle
          : clock >= 1
          ? ClockLimit.boost
          : thermal <= cap
          ? ClockLimit.heat
          : ClockLimit.power;
      heat = (heat + .18 * power - (.035 + .22 * cooling) * heat).clamp(
        0.0,
        1.0,
      );
      samples.add((
        demand: demand,
        clock: clock,
        power: power,
        heat: heat,
        limit: limit,
      ));
    }
  }
  final double budget, cooling;
  final samples = <PowerSample>[];
}
