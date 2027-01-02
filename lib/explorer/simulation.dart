// A small teaching model. Issue width, latencies and coherence messages
// are illustrative. Only one cache line and two cores are modeled.
enum Source {
  l1('L1'),
  l2('L2'),
  l3('L3'),
  ram('RAM');

  const Source(this.label);
  final String label;
}

enum Unit { coreA, l1a, l2a, l3a, fabric, ram, l3b, l2b, l1b, coreB }

enum Packet { request, data, invalidate, ack }

typedef Transfer = ({Unit from, Unit to, Packet kind});

enum Op {
  load('LD   R1, [X]'),
  add('ADD  R2, 2, 3'),
  mul('MUL  R3, R1, R2'),
  branch('BGT  R3, 30'),
  fall('ADD  R4, R2, 1'),
  taken('SUB  R4, R2, 1'),
  store('ST   [X], R4');

  const Op(this.code);
  final String code;
}

enum StateAtCycle {
  idle,
  fetch,
  decode,
  dispatch,
  wait,
  run,
  ready,
  flushed,
  retired,
}

enum LineState { invalid, shared, modified }

class Cycle {
  Cycle._(_Machine m, this.caption, this.transfers)
    : states = List.unmodifiable(m.states),
      values = List.unmodifiable(m.values),
      aCache = List.unmodifiable(m.first.cache),
      bCache = List.unmodifiable(m.second.cache),
      retired = List.unmodifiable(m.retired),
      memory = m.memory,
      first = m.first.state,
      second = m.second.state,
      firstValue = m.first.copy,
      secondValue = m.second.copy,
      branchTaken = m.branchTaken;

  final String caption;
  final List<Transfer> transfers;
  final List<StateAtCycle> states;
  final List<int?> values, aCache, bCache;
  final List<Op> retired;
  final int memory;
  final LineState first, second;
  final int? firstValue, secondValue;
  final bool? branchTaken;

  bool isSpeculative(Op op) =>
      (op == Op.fall || op == Op.taken) &&
      branchTaken == null &&
      states[op.index] != StateAtCycle.idle;
}

class CpuSimulation {
  CpuSimulation({
    this.source = Source.ram,
    this.input = 7,
    this.predictTaken = false,
  }) {
    final machine = _Machine(source, input, predictTaken);
    final trace = <Cycle>[];
    do {
      trace.add(machine.tick());
      if (trace.length > 100) throw StateError('Instruction stream stalled');
    } while (!machine.done);
    cycles = List.unmodifiable(trace);
  }

  final Source source;
  final int input;
  final bool predictTaken;
  late final List<Cycle> cycles;
  int get last => cycles.length - 1;
  int get loadReady =>
      cycles.indexWhere((c) => c.values[Op.load.index] != null);
  int get blockedMultiply =>
      cycles.where((c) => c.states[Op.mul.index] == StateAtCycle.wait).length;
  int get resolution => cycles.indexWhere((c) => c.branchTaken != null);
  bool get mispredicted => cycles.last.branchTaken != predictTaken;
  double position = 0, speed = 1;
  bool playing = false;
  int get index => position.floor();
  Cycle get frame => cycles[index];
  double get fraction => position - index;

  void seek(double value) {
    playing = false;
    position = value.clamp(0.0, last.toDouble());
  }

  void toggle() {
    if (index == last) position = 0;
    playing = !playing;
  }

  bool update(double dt) {
    if (!playing) return false;
    final old = index;
    position += dt * speed;
    if (position >= last) seek(last.toDouble());
    return old != index;
  }
}

const _pathA = [
  Unit.coreA,
  Unit.l1a,
  Unit.l2a,
  Unit.l3a,
  Unit.fabric,
  Unit.ram,
];
const _pathB = [
  Unit.coreB,
  Unit.l1b,
  Unit.l2b,
  Unit.l3b,
  Unit.fabric,
  Unit.ram,
];

class _Core {
  _Core(this.path, Source source, int input) {
    if (source != Source.ram) {
      cache[source.index] = input;
      state = LineState.shared;
    }
  }
  final List<Unit> path;
  final cache = List<int?>.filled(3, null);
  int cursor = 0;
  int? response;
  bool complete = false;
  LineState state = LineState.invalid;
  int? get copy => cache[0] ?? cache[1] ?? cache[2];

  // A hit reverses the request immediately. Transit through the L3 interface
  // does not force an L3 fill on a memory return.
  String read(int memory, List<Transfer> wire) {
    final from = path[cursor];
    final returning = response != null;
    cursor += returning ? -1 : 1;
    wire.add((
      from: from,
      to: path[cursor],
      kind: returning ? Packet.data : Packet.request,
    ));
    if (returning) {
      if (cursor == 0) {
        complete = true;
        state = LineState.shared;
        return 'X = $response reaches the core. MUL still waits for R1.';
      }
      if (cursor <= 2) {
        cache[cursor - 1] = response;
        state = LineState.shared;
      }
      return switch (cursor) {
        4 =>
          'The memory controller sends the line containing X = $response across the fabric.',
        3 => 'The line reaches CCD 1. It can pass the shared L3 interface without filling L3.',
        2 => 'The returning line fills Core A’s private L2. MUL still needs the load result.',
        _ =>
          'L1 now holds X = $response. The load can forward that value to R1.',
      };
    }
    if (cursor <= 3) {
      response = cache[cursor - 1];
      return response == null
          ? 'L$cursor miss. The lookup continues to the next level.'
          : 'L$cursor hit. Core A can use this copy without going to RAM.';
    }
    if (cursor == 5) {
      response = memory;
      return 'RAM supplies X = $memory after all three cache lookups missed.';
    }
    return 'The read crosses Infinity Fabric toward the memory controller.';
  }

  void install(int? value, LineState mode) {
    cache[0] = cache[1] = value;
    cache[2] = null;
    state = mode;
  }
}

class _Machine {
  _Machine(Source source, int input, this.prediction)
    : first = _Core(_pathA, source, input),
      second = _Core(_pathB, Source.ram, input),
      memory = input;
  final bool prediction;
  final _Core first, second;
  int memory;
  final states = List.filled(Op.values.length, StateAtCycle.idle);
  final values = List<int?>.filled(Op.values.length, null);
  final retired = <Op>[];
  final pending = <Op>[];
  bool? branchTaken;
  int cycle = 0, coherence = 0;
  bool done = false;
  late List<Transfer> wire;
  String note = '';

  void _fetch(Op op) {
    pending.add(op);
    states[op.index] = StateAtCycle.fetch;
  }

  void _finish(Op op, int value) {
    states[op.index] = StateAtCycle.ready;
    values[op.index] = value;
  }

  void _retire() {
    // Older unfinished operations hold up retirement, but not issue.
    for (int lane = 0; lane < 2 && pending.isNotEmpty; lane++) {
      final op = pending.first;
      if (states[op.index] != StateAtCycle.ready) break;
      states[op.index] = StateAtCycle.retired;
      retired.add(pending.removeAt(0));
    }
  }

  void _resolve() {
    final actual = values[Op.mul.index]! > 30;
    branchTaken = actual;
    _finish(Op.branch, actual ? 1 : 0);
    final outcome = 'R3 = ${values[Op.mul.index]} ${actual ? ">" : "≤"} 30.';
    if (actual != prediction) {
      final wrong = pending.removeLast();
      states[wrong.index] = StateAtCycle.flushed;
      values[wrong.index] = null;
      _fetch(actual ? Op.taken : Op.fall);
      note =
          '$outcome Flush the speculative R4 and fetch ${actual ? "SUB" : "ADD"} instead.';
    } else {
      note =
          '$outcome Correct prediction. The speculative R4 can retire after the branch.';
    }
    _fetch(Op.store);
  }

  // Simplified write-invalidate exchange. Core B re-reads X after the
  // store becomes visible. The owner supplies the new value and writes back.
  void _share() {
    void send(Unit from, Unit to, Packet kind) {
      wire.add((from: from, to: to, kind: kind));
    }

    final result = values[Op.store.index]!;
    switch (coherence++) {
      case 0:
        send(Unit.coreA, Unit.fabric, Packet.invalidate);
        note =
            'ST retires. Core A requests ownership before other cores can see X = $result.';
      case 1:
        send(Unit.fabric, Unit.coreB, Packet.invalidate);
        note = 'The fabric asks Core B to invalidate its shared copy.';
      case 2:
        second.install(null, LineState.invalid);
        send(Unit.coreB, Unit.fabric, Packet.ack);
        note = 'Core B drops its copy and acknowledges the invalidation.';
      case 3:
        send(Unit.fabric, Unit.coreA, Packet.ack);
        note = 'The acknowledgement returns. Core A can now modify the line.';
      case 4:
        first.install(result, LineState.modified);
        send(Unit.coreB, Unit.fabric, Packet.request);
        note =
            'Core A owns X = $result. RAM still holds $memory. Core B reads X again.';
      case 5:
        send(Unit.fabric, Unit.coreA, Packet.request);
        note = 'The fabric requests the latest value from the modified owner.';
      case 6:
        send(Unit.coreA, Unit.fabric, Packet.data);
        note =
            'Core A forwards the updated line instead of using stale memory.';
      case 7:
        send(Unit.fabric, Unit.coreB, Packet.data);
        send(Unit.fabric, Unit.ram, Packet.data);
        note = 'This example also writes back to RAM while Core B receives the line.';
      default:
        memory = result;
        first.install(result, LineState.shared);
        second.install(result, LineState.shared);
        note =
            'Both cores now read X = $result. All surviving instructions retired in order.';
        done = true;
    }
  }

  Cycle tick() {
    wire = [];
    note = 'Core A fetches instructions while Core B reads X on the other CCD.';
    var resolveBranch = false;
    var arithmeticFinished = false;
    _retire();
    if (!second.complete) second.read(memory, wire);
    if (retired.contains(Op.store)) {
      if (second.complete) {
        _share();
      } else {
        note = 'The store waits for the earlier read from Core B to finish.';
      }
    } else {
      // Complete older work first. Forwarded values are usable before retirement.
      for (final op in Op.values) {
        if (states[op.index] != StateAtCycle.run) continue;
        switch (op) {
          case Op.load:
            if (first.complete) _finish(op, first.response!);
          case Op.add:
            arithmeticFinished = true;
            _finish(op, 2 + 3);
            note = 'ADD finishes early with R2 = 5. It must wait behind the older load to retire.';
          case Op.mul:
            _finish(op, values[0]! * values[1]!);
            note =
                'R3 = ${values[2]}. The branch can compare that result with 30.';
          case Op.branch:
            resolveBranch = true;
          case Op.fall:
          case Op.taken:
            arithmeticFinished = true;
            _finish(op, values[1]! + (op == Op.taken ? -1 : 1));
            note = branchTaken == null
                ? 'A speculative instruction produces R4 = ${values[op.index]}. It cannot retire yet.'
                : 'The corrected path produces R4 = ${values[op.index]}.';
          case Op.store:
            _finish(op, values[branchTaken! ? Op.taken.index : Op.fall.index]!);
            note =
                'ST is ready to retire with R4 = ${values[op.index]}. Core B still has X = $memory.';
        }
      }
      // Operands gate execution independently of program order.
      for (final op in Op.values) {
        final i = op.index;
        switch (states[i]) {
          case StateAtCycle.fetch:
            states[i] = StateAtCycle.decode;
            if (op == Op.store) note = _storeStage('Decode');
          case StateAtCycle.decode:
            states[i] = StateAtCycle.dispatch;
            if (op == Op.store) note = _storeStage('Dispatch');
          case StateAtCycle.dispatch:
          case StateAtCycle.wait:
            final ready = switch (op) {
              Op.load || Op.add => true,
              Op.mul => values[0] != null && values[1] != null,
              Op.branch => values[2] != null,
              Op.fall || Op.taken => values[1] != null,
              Op.store =>
                branchTaken != null && values[branchTaken! ? 5 : 4] != null,
            };
            states[i] = ready ? StateAtCycle.run : StateAtCycle.wait;
            if (op == Op.mul && ready) {
              note = 'MUL starts with R1 = ${values[0]} and R2 = ${values[1]}.';
            } else if (op == Op.store && !ready) {
              note = 'The store waits for R4 while the corrected arithmetic instruction executes.';
            } else if (op == Op.store && ready) {
              note = 'The surviving path supplies R4. The store can now compute its data.';
            }
          default:
            break;
        }
      }
      if (resolveBranch) _resolve();
      if (cycle == 0) {
        _fetch(Op.load);
        _fetch(Op.add);
      }
      if (cycle == 1) {
        _fetch(Op.mul);
        _fetch(Op.branch);
        note = 'Decode the load and independent ADD. Fetch MUL and the branch.';
      }
      if (cycle == 2) {
        _fetch(prediction ? Op.taken : Op.fall);
        note =
            'Dispatch LD and ADD to the scheduler. Predict ${prediction ? "taken" : "fall-through"} and fetch the speculative ${prediction ? "SUB" : "ADD"}.';
      }
      if (states[0] == StateAtCycle.run && !first.complete) {
        final status = first.read(memory, wire);
        if (arithmeticFinished) {
          note = '$status $note';
        } else {
          note = status;
        }
      }
    }
    cycle++;
    return Cycle._(this, note, List.unmodifiable(wire));
  }

  String _storeStage(String stage) {
    if (branchTaken == prediction) {
      return '$stage ST. The predicted path supplied R4 = ${values[branchTaken! ? Op.taken.index : Op.fall.index]}.';
    }
    return '$stage the corrected ${branchTaken! ? "SUB" : "ADD"} and the following ST.';
  }
}
