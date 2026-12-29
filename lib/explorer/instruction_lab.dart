import 'dart:math';

import 'workload.dart';

const labExample = [
  Instruction.ram,
  Instruction.mul,
  Instruction.independent,
  Instruction.mul,
];

enum IssueMode {
  ordered('In order'),
  window('Windowed');

  const IssueMode(this.label);
  final String label;
}

enum OpPhase { outside, input, order, slot, issue, running, ready, retired }

/// Rows use program order. The first tick after a result is ready is "end".
/// Retirement is a logical prefix of finished work, with no extra tick cost.
class IssuePlan {
  IssuePlan(List<Instruction> program, this.mode) {
    final run = WorkloadRun.sandbox(
      program,
      inOrder: mode == IssueMode.ordered,
    );
    ops = run.sandboxOps;
    issued = List.filled(run.frames.length, -1);
    var prefix = 0;
    for (final (row, op) in ops.indexed) {
      issued[op.start] = row;
      prefix = max(prefix, op.end);
      retiredAt.add(prefix);
    }
  }
  final IssueMode mode;
  late final List<ScheduledOp> ops;
  late final List<int> issued;
  final retiredAt = <int>[];
  int get ticks => issued.length;
  int get unused => ticks - ops.length;
  int get utilization => (100 * ops.length / ticks).round();
  int get result => ops.last.result;

  OpPhase phase(int row, int tick) {
    final op = ops[row];
    if (tick < op.admitted) return OpPhase.outside;
    if (tick >= retiredAt[row]) return OpPhase.retired;
    if (tick >= op.end) return OpPhase.ready;
    if (tick == op.start) return OpPhase.issue;
    if (tick > op.start) return OpPhase.running;
    if (row > 0 && op.op.dependent && tick < ops[row - 1].end) {
      return OpPhase.input;
    }
    if (mode == IssueMode.ordered && row > 0 && tick < ops[row - 1].start) {
      return OpPhase.order;
    }
    return OpPhase.slot;
  }

  int follow(int tick) {
    if (issued[tick] >= 0) return issued[tick];
    for (int i = 0; i < ops.length; i++) {
      if (phase(i, tick) == OpPhase.running) return i;
    }
    return ops.length - 1;
  }

  String describe(int row, int tick) {
    final op = ops[row];
    return switch (phase(row, tick)) {
      OpPhase.outside => 'Outside the four-operation window.',
      OpPhase.input =>
        'Waiting for #$row to produce ${ops[row - 1].result} at the end of tick ${ops[row - 1].end}.',
      OpPhase.order => 'Ready, but #$row must issue first.',
      OpPhase.slot => 'Ready, but #${issued[tick] + 1} uses this issue slot.',
      OpPhase.ready =>
        'Result ${op.result} is ready. An older operation still has to finish.',
      OpPhase.retired =>
        'Result ${op.result} retired in program order after tick ${retiredAt[row]}.',
      OpPhase.issue || OpPhase.running => _execution(row, tick),
    };
  }

  String _execution(int row, int tick) {
    final op = ops[row];
    final input = row == 0 ? 1 : ops[row - 1].result;
    if (op.op.load) {
      final offset = tick - op.start;
      if (tick + 1 == op.end) {
        return 'Load returns ${op.result} from ${op.op.label.substring(3)} at the end of this tick.';
      }
      return switch (offset) {
        0 => 'Compute the address and check L1 data. L1 misses.',
        1 => 'L2 misses. Request the line from L3.',
        2 => 'L3 misses. Request data beyond the core.',
        3 => 'Send a request through Infinity Fabric.',
        6 => 'The data is returning to the core.',
        _ => 'Waiting for the memory controller.',
      };
    }
    final expression = switch (op.op) {
      Instruction.mul => '$input × 2',
      Instruction.add => '$input + 1',
      _ => '2 + 3',
    };
    return '$expression = ${op.result} · Ready at the end of tick ${op.end}.';
  }
}

class InstructionLab {
  InstructionLab([List<Instruction> program = labExample]) {
    load(program);
  }

  late List<IssuePlan> plans;
  late List<Instruction> code;
  IssueMode mode = IssueMode.window;
  IssuePlan get plan => plans[mode.index];
  int? pinned;
  double position = 0;
  bool playing = false;
  bool animatingRoute = false;
  double speed = 1;
  bool get ended => position >= plan.ticks;
  int get tick => min(plan.ticks - 1, position.floor());
  double get fraction => position - tick;
  int get row => pinned ?? plan.follow(tick);

  void load(List<Instruction> program) {
    final next = [
      for (final mode in IssueMode.values) IssuePlan(program, mode),
    ];
    plans = next;
    code = List.unmodifiable(program);
    pinned = null;
    seek(0);
  }

  void seek(int index) {
    playing = false;
    animatingRoute = false;
    position = index.clamp(0, plan.ticks - 1).toDouble();
  }

  void select(IssueMode next) {
    final current = tick;
    mode = next;
    seek(current);
  }

  void toggle() {
    if (ended) position = 0;
    animatingRoute = true;
    playing = !playing;
  }

  bool advance(double dt) {
    if (!playing || dt <= 0) return false;
    final before = tick;
    position = min(plan.ticks.toDouble(), position + dt * speed);
    if (ended) playing = false;
    return tick != before || ended;
  }
}
