import 'dart:math';

import 'data.dart';

/// Workload ticks are illustrative scheduling intervals, never CPU cycles.
/// Site numbers match the existing schematic, including the disabled sites.
class CoreSite {
  const CoreSite(this.ccd, this.site, this.core);
  final int ccd, site;
  final int? core;
  String get name => 'CCD ${ccd + 1} · Site ${site + 1}';
}

final coreSites = _mapSites();
List<CoreSite> _mapSites() {
  var id = 0;
  return List.unmodifiable([
    for (var die = 0; die < 2; die++)
      for (var i = 0; i < 8; i++)
        CoreSite(die, i, ccdParts[i].inside == Level.core ? id++ : null),
  ]);
}

enum CpuPreset {
  gaming('Gaming', 'A main thread runs alongside short worker tasks.'),
  rendering('Rendering', 'All twelve cores work on independent tiles.'),
  multitasking(
    'Multitasking',
    'Short jobs overlap with longer background tasks.',
  ),
  memory('Memory-intensive', 'Workers stream data and wait for cache misses.');

  const CpuPreset(this.title, this.description);
  final String title, description;
}

enum Instruction {
  l1('LD L1', 1),
  l2('LD L2', 2),
  l3('LD L3', 3),
  ram('LD RAM', 8),
  add('ADD +1', 1, dependent: true),
  mul('MUL ×2', 3, dependent: true),
  independent('ADD 2+3', 1);

  const Instruction(this.label, this.ticks, {this.dependent = false});
  final String label;
  final int ticks;
  final bool dependent;
  bool get load => index <= ram.index;
}

const sampleProgram = [
  Instruction.ram,
  Instruction.mul,
  Instruction.independent,
  Instruction.add,
];

/// One sequence for an Explorer session, including nested core inspections.
/// Runs keep their own snapshots so editing never mutates a comparison.
class InstructionProgram {
  List<Instruction>? _code;
  List<Instruction>? get code => _code;

  void replace(List<Instruction> next) {
    _code = List.unmodifiable(next);
  }
}

enum Activity { active, memory, dependency, idle }

class ScheduledOp {
  const ScheduledOp(this.op, this.admitted, this.start, this.result);
  final Instruction op;
  final int admitted, start, result;
  int get end => start + op.ticks;
}

class ThreadTick {
  Activity activity = Activity.idle;
  ScheduledOp? issued;
  bool queued = false;
  String get description => switch (activity) {
    Activity.active => issued?.op.label ?? 'executing',
    Activity.memory => 'memory wait',
    Activity.dependency => queued ? 'slot wait' : 'input wait',
    Activity.idle => 'idle',
  };
}

class CoreTick extends ThreadTick {
  late final threads = [ThreadTick(), ThreadTick()];
  int l1 = 0, l2 = 0, l3 = 0, requests = 0, replies = 0, io = 0;
}

class WorkloadFrame {
  // Deepest cache touched on this tick, before the visual history is added.
  int cacheLevel = 0;
  final runningByDie = [0, 0];
  int waitingThreads = 0;
  int get runningThreads => runningByDie[0] + runningByDie[1];
  final cores = List.generate(12, (_) => CoreTick());
  final l3 = [0, 0], requests = [0, 0], replies = [0, 0];
  int active = 0, memory = 0, dependency = 0, io = 0, queued = 0;
  int get waiting => memory + dependency;
  int get idle => cores.length - active - waiting;
  int get reads => requests[0] + requests[1];
  int get returns => replies[0] + replies[1];

  String get explanation {
    if (memory > 0 && memory >= dependency) {
      return 'Memory wait · $memory ${memory == 1 ? "core needs" : "cores need"} data from beyond L3. Independent work can hide part of the wait.';
    }
    if (dependency > 0) {
      return 'Dependency · $dependency ${dependency == 1 ? "core is" : "cores are"} waiting for an earlier result before the next operation can issue.';
    }
    if (queued > 0) {
      return 'Issue limit · $queued more ready ${queued == 1 ? "operation is" : "operations are"} queued. Each modeled core starts one per tick.';
    }
    return 'Execution · Cores finish their assigned work. Idle cores have no task scheduled this tick.';
  }
}

class WorkloadRun {
  WorkloadRun.preset(CpuPreset preset)
    : this._(preset, null, List.generate(12, (i) => _job(preset, i)));

  WorkloadRun.live(CpuPreset preset)
    : this._(
        preset,
        null,
        List.generate(12, (i) => _job(preset, i)),
        paired: true,
      );

  factory WorkloadRun.sandbox(List<Instruction> code, {bool inOrder = false}) {
    if (code.isEmpty || code.length > 8) {
      throw ArgumentError('Choose one to eight instructions.');
    }
    final copy = List<Instruction>.unmodifiable(code);
    return WorkloadRun._(null, copy, [copy], inOrder: inOrder);
  }

  WorkloadRun._(
    this.preset,
    this.code,
    List<List<Instruction>> jobs, {
    this.paired = false,
    bool inOrder = false,
  }) {
    for (int core = 0; core < jobs.length; core++) {
      final delay = switch (preset) {
        CpuPreset.gaming => core == 0 ? 0 : 1 + core % 4,
        CpuPreset.multitasking => core % 5,
        CpuPreset.memory => core % 3,
        _ => 0,
      };
      if (paired) {
        // Two independent copies of the job with staggered starts. Reserve
        // alternately, sharing the model's one issue opportunity per tick.
        final used = <int>{};
        final a = <ScheduledOp>[], b = <ScheduledOp>[];
        for (final op in jobs[core]) {
          _reserve(a, op, delay, used);
          _reserve(b, op, delay + 1 + core % 3, used);
        }
        _record(core, a, thread: 0);
        _record(core, b, thread: 1);
        continue;
      }
      final schedule = _schedule(jobs[core], delay, inOrder);
      if (code != null) sandboxOps = List.unmodifiable(schedule);
      _record(core, schedule);
    }
    // Preserve raw touches across the start of a repeating timeline.
    final tail = [
      if (paired)
        for (int t = -3; t < 0; t++)
          [for (final c in frames[t % frames.length].cores) (c.l1, c.l2, c.l3)],
    ];
    // Cache counters cover the last four ticks. Accumulate
    // backwards so the source counters still represent individual events.
    for (int i = frames.length - 1; i >= 0; i--) {
      final frame = frames[i];
      for (int c = 0; c < frame.cores.length; c++) {
        final state = frame.cores[c];
        frame.cacheLevel = max(
          frame.cacheLevel,
          state.l3 > 0
              ? 3
              : state.l2 > 0
              ? 2
              : state.l1 > 0
              ? 1
              : 0,
        );
        for (int j = i; j < tail.length; j++) {
          final previous = tail[j][c];
          state.l1 += previous.$1;
          state.l2 += previous.$2;
          state.l3 += previous.$3;
        }
        for (int j = max(0, i - 3); j < i; j++) {
          final earlier = frames[j].cores[c];
          state.l1 += earlier.l1;
          state.l2 += earlier.l2;
          state.l3 += earlier.l3;
        }
        final die = c ~/ 6;
        if (paired) {
          for (final thread in state.threads) {
            if (thread.activity == Activity.active) {
              frame.runningByDie[die]++;
            } else if (thread.activity != Activity.idle) {
              frame.waitingThreads++;
            }
            if (state.activity == Activity.idle ||
                thread.activity == Activity.active ||
                (state.activity == Activity.dependency &&
                    thread.activity == Activity.memory)) {
              state.activity = thread.activity;
            }
          }
        }
        frame.l3[die] += state.l3;
        frame.requests[die] += state.requests;
        frame.replies[die] += state.replies;
        frame.io += state.io;
        switch (state.activity) {
          case Activity.active:
            frame.active++;
          case Activity.memory:
            frame.memory++;
          case Activity.dependency:
            frame.dependency++;
          case Activity.idle:
            break;
        }
      }
      active += frame.active;
      memory += frame.memory;
      dependency += frame.dependency;
      reads += frame.reads;
      queued += frame.queued;
    }
  }

  final CpuPreset? preset;
  final bool paired;
  final List<Instruction>? code;
  List<ScheduledOp> sandboxOps = const [];
  final frames = <WorkloadFrame>[];
  int active = 0,
      memory = 0,
      dependency = 0,
      reads = 0,
      queued = 0,
      operations = 0;
  String get title => preset?.title ?? 'Sandbox';

  static List<Instruction> _job(CpuPreset preset, int c) {
    const tile = [
      Instruction.l2,
      Instruction.mul,
      Instruction.add,
      Instruction.l1,
      Instruction.mul,
      Instruction.independent,
      Instruction.add,
    ];
    const thread = [
      Instruction.l3,
      Instruction.mul,
      Instruction.add,
      Instruction.independent,
      Instruction.mul,
      Instruction.add,
    ];
    const stream = [Instruction.ram, Instruction.mul, Instruction.add];
    return switch (preset) {
      CpuPreset.gaming =>
        c == 0
            ? [...thread, ...stream, ...thread, ...thread]
            : c < 5 || c == 6
            ? [...tile, ...thread]
            : [],
      CpuPreset.rendering => [
        if (c.isEven) Instruction.l3,
        for (int n = 0; n < 5; n++) ...tile,
      ],
      CpuPreset.multitasking => [
        for (int n = 0; n < 1 + c % 4; n++)
          ...switch (c % 3) {
            0 => stream,
            1 => thread,
            _ => tile,
          },
      ],
      CpuPreset.memory => [for (int n = 0; n < 5; n++) ...stream],
    };
  }

  // Reserve the first open slot after the input is ready. Younger independent
  // work fills holes left by blocked consumers. Each load reads a sample 7.
  static List<ScheduledOp> _schedule(
    List<Instruction> job,
    int delay,
    bool inOrder,
  ) {
    final used = <int>{};
    final result = <ScheduledOp>[];
    for (final op in job) {
      _reserve(result, op, delay, used, inOrder: inOrder);
    }
    return result;
  }

  static void _reserve(
    List<ScheduledOp> result,
    Instruction op,
    int delay,
    Set<int> used, {
    bool inOrder = false,
  }) {
    // Only four instructions are visible at once in this teaching model.
    // The oldest must finish before its slot admits more work.
    var admitted = result.lastOrNull?.admitted ?? delay;
    if (result.length >= 4) {
      admitted = max(admitted, result[result.length - 4].end);
    }
    final input = result.lastOrNull;
    var tick = op.dependent && input != null
        ? max(input.end, admitted)
        : admitted;
    // Same inputs, admission window and capacity. Only bypass differs.
    if (inOrder && input != null) tick = max(tick, input.start + 1);
    while (!used.add(tick)) {
      tick++;
    }
    final value = input?.result ?? 1;
    result.add(
      ScheduledOp(op, admitted, tick, switch (op) {
        Instruction.add => value + 1,
        Instruction.mul => value * 2,
        Instruction.independent => 5,
        _ => 7,
      }),
    );
  }

  void _record(int core, List<ScheduledOp> ops, {int? thread}) {
    if (ops.isEmpty) return;
    operations += ops.length;
    final end = ops.map((s) => s.end).reduce(max);
    while (frames.length < end) {
      frames.add(WorkloadFrame());
    }
    CoreTick at(int t) => frames[t].cores[core];
    ThreadTick lane(int t) => thread == null ? at(t) : at(t).threads[thread];
    for (final s in ops) {
      final t = s.start;
      at(t).issued = s;
      if (thread != null) lane(t).issued = s;
      if (!s.op.load) continue;
      at(t).l1++;
      if (s.op.ticks >= 2) at(t + 1).l2++;
      if (s.op.ticks >= 3) at(t + 2).l3++;
      if (s.op == Instruction.ram) {
        at(t + 3).requests++;
        at(t + 4).io++;
        at(t + 5).io++;
        at(t + 6).replies++;
        at(t + 7).l3++;
        at(t + 7).l2++;
        at(t + 7).l1++;
      }
    }
    for (int t = ops.first.admitted; t < end; t++) {
      final state = lane(t);
      bool pending = false, ram = false, blocked = false;
      for (int i = 0; i < ops.length; i++) {
        final s = ops[i];
        if (t < s.admitted) continue;
        if (s.start > t) {
          if (!s.op.dependent || i == 0 || ops[i - 1].end <= t) {
            frames[t].queued++;
            state.queued = true;
          }
          blocked = true;
        } else if (t < s.end) {
          pending = true;
          if (s.op == Instruction.ram && t >= s.start + 3) ram = true;
        }
      }
      state.activity = state.issued != null
          ? Activity.active
          : ram
          ? Activity.memory
          : blocked
          ? Activity.dependency
          : pending
          ? Activity.active
          : Activity.idle;
    }
  }
}

class WorkloadClock {
  WorkloadClock(this.run);
  final WorkloadRun run;
  double position = 0, speed = 1;
  bool playing = false;
  int get last => run.frames.length - 1;
  int get index => min(last, position.floor());
  bool get ended => position >= last + 1;
  WorkloadFrame get frame => run.frames[index];

  void seek(int tick) {
    playing = false;
    position = tick.clamp(0, last).toDouble();
  }

  void toggle() {
    if (ended) position = 0;
    playing = !playing;
  }

  bool advance(double dt) {
    if (!playing || dt <= 0) return false;
    final previous = index;
    if (run.paired) {
      position = (position + dt * 2 * speed) % (last + 1);
      return previous != index;
    }
    position = min(last + 1.0, position + dt * 2 * speed);
    if (ended) playing = false;
    return previous != index || ended;
  }
}
