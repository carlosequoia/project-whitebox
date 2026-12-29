import 'simulation.dart';

enum Predictor {
  fixed('Always taken'),
  last('Last result'),
  counter('2-bit counter');

  const Predictor(this.label);
  final String label;
}

enum PatternRun {
  loop('Loop', [7, 7, 7, 4, 7, 7, 7, 4]),
  alternating('Alternating', [7, 4, 7, 4, 7, 4, 7, 4]),
  change('Phase change', [4, 4, 4, 4, 7, 7, 7, 7]);

  const PatternRun(this.label, this.inputs);
  final String label;
  final List<int> inputs;
}

typedef Prediction = ({int before, int after, CpuSimulation run});

/// Separate executions of the same branch. Only predictor state persists.
/// The three teaching rules do not describe the processor's actual predictor.
class BranchStudy {
  BranchStudy(this.source);
  final Source source;
  final _runs = <(int, bool), CpuSimulation>{};

  List<Prediction> trace(Predictor policy, List<int> inputs) {
    var state = policy == Predictor.counter ? 2 : 1;
    final history = <Prediction>[];
    for (final x in inputs) {
      final before = state;
      final taken = policy == Predictor.counter ? state >= 2 : state == 1;
      final run = _runs.putIfAbsent((
        x,
        taken,
      ), () => CpuSimulation(source: source, input: x, predictTaken: taken));
      final actual = run.cycles.last.branchTaken!;
      state = switch (policy) {
        Predictor.fixed => 1,
        Predictor.last => actual ? 1 : 0,
        Predictor.counter => (state + (actual ? 1 : -1)).clamp(0, 3),
      };
      history.add((before: before, after: state, run: run));
    }
    return history;
  }
}
