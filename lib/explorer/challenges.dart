import 'cache_experiment.dart';
import 'smt.dart';
import 'workload.dart';

enum Puzzle {
  latency(
    'Load',
    'Hide the memory wait',
    'Start three independent adds and one load–multiply pair. Keep the multiply with its input.',
    'Start the long load early so independent adds can run during its wait.',
    11,
    'ticks',
  ),
  locality(
    'Cache',
    'Keep lines close',
    'Read each line twice. Lines 0, 2 and 4 all compete for two slots in the same set.',
    'Reuse a line before two other lines push it out of the set.',
    3,
    'misses',
  ),
  slots(
    'SMT',
    'Share the core',
    'Reorder B to avoid conflicts with A. Each thread requests one slot per step. I integer, M memory, V vector.',
    'Pair every integer request with a memory or vector request.',
    6,
    'steps',
  );

  const Puzzle(
    this.label,
    this.title,
    this.task,
    this.tip,
    this.target,
    this.unit,
  );
  final String label, title, task, tip, unit;
  final int target;
  static const _lines = [0, 2, 4, 0, 2, 4];
  List<String> get tiles => switch (this) {
    latency => const ['ADD', 'ADD', 'ADD', 'LD ×2'],
    locality => [for (final line in _lines) '$line'],
    slots => [for (final slot in Pairing.mixed.second) slot.code],
  };

  Trial evaluate(List<int> order) {
    switch (this) {
      case latency:
        final run = WorkloadRun.sandbox([
          for (final id in order)
            if (id == 3) ...[
              Instruction.ram,
              Instruction.mul,
            ] else
              Instruction.independent,
        ]);
        return Trial(run.frames.length, [
          for (final op in run.sandboxOps)
            '${op.op.label}  ·  start ${op.start + 1}  ·  end ${op.end}',
        ]);
      case locality:
        final trace = traceCache([for (final id in order) _lines[id]]);
        return Trial(trace.length - trace.last.hits, [
          for (final read in trace)
            'Line ${read.line}  ·  ${read.hit ? "hit" : "miss"}${read.victim == null ? "" : "  ·  evict ${read.victim}"}',
        ]);
      case slots:
        final a = Pairing.mixed.second;
        final steps = ThreadRun.schedule(a, [
          for (final id in order) a[id],
        ], Placement.smt);
        return Trial(steps.length, [
          for (final s in steps) 'A  ${_issue(s.a)}    B  ${_issue(s.b)}',
        ]);
    }
  }

  static String _issue(Issue issue) =>
      issue.waiting ? 'wait' : issue.request?.code ?? 'idle';
}

class Trial {
  const Trial(this.cost, this.events);
  final int cost;
  final List<String> events;
}

class Challenge {
  Challenge(this.puzzle);
  final Puzzle puzzle;
  late final tiles = puzzle.tiles;
  late final _initial = List.generate(tiles.length, (i) => i);
  late final _order = [..._initial];
  late final baseline = puzzle.evaluate(_initial);
  int? selected, best;
  int attempts = 0;
  Trial? result;
  bool get solved => best != null && best! <= puzzle.target;
  String tile(int index) => tiles[_order[index]];

  // Save tile IDs rather than labels. Several positions may have the same
  // caption, and a restored order must contain each original tile once.
  Map<String, Object> snapshot() => {
    'order': [..._order],
    'attempts': attempts,
    'showResult': result != null,
  };

  void restore(Object? savedBest, Object? draft) {
    final maximum = switch (puzzle) {
      Puzzle.latency => baseline.cost, // The load starts last.
      Puzzle.locality => tiles.length,
      Puzzle.slots => tiles.length * 2,
    };
    if (savedBest is int &&
        savedBest >= puzzle.target &&
        savedBest <= maximum) {
      best = savedBest;
    }
    if (draft is! Map) return;
    if (draft['attempts'] case final int count when count >= 0) {
      attempts = count;
    }
    final ids = draft['order'];
    if (ids is! List ||
        ids.length != _order.length ||
        ids.any((id) => id is! int || id < 0 || id >= _order.length) ||
        ids.toSet().length != _order.length) {
      return;
    }
    _order.setAll(0, ids.cast<int>());
    if (draft['showResult'] == true && attempts > 0) {
      // Recompute the explanation from the simulator without logging a run.
      result = puzzle.evaluate(_order);
      if (best == null || result!.cost < best!) best = result!.cost;
    }
  }

  void tap(int index) {
    final first = selected;
    if (first == null) {
      selected = index;
      return;
    }
    selected = null;
    if (tile(first) == tile(index)) return;
    final tmp = _order[first];
    _order[first] = _order[index];
    _order[index] = tmp;
    result = null;
  }

  void run() {
    selected = null;
    final trial = puzzle.evaluate(_order);
    attempts++;
    if (best == null || trial.cost < best!) best = trial.cost;
    result = trial;
  }

  void reset() {
    selected = null;
    _order.setAll(0, _initial);
    result = null;
  }
}

/// Lives with the explorer so a trip back to a lesson preserves each attempt.
class ChallengeSession {
  final challenges = [for (final puzzle in Puzzle.values) Challenge(puzzle)];
  int index = 0;
  Challenge get current => challenges[index];
  int get solved => challenges.where((c) => c.solved).length;
}
