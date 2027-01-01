import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'game_lifecycle.dart';
import '../audio/sound.dart';
import 'palette.dart';
import 'simulation.dart';

/// The network and issue chart share one clock. Seeking reuses the same
/// snapshots and the fractional cycle determines packet and cursor positions.
class SimulationGame extends Game with GameLifecycle {
  SimulationGame() {
    _prepareLabels();
  }
  CpuSimulation run = CpuSimulation();
  final revision = ValueNotifier(0);

  void configure({Source? source, int? input, bool? prediction}) {
    sound.play(Cue.toggle);
    run = CpuSimulation(
      source: source ?? run.source,
      input: input ?? run.input,
      predictTaken: prediction ?? run.predictTaken,
    )..speed = run.speed;
    _prepareLabels();
    revision.value++;
  }

  void toggle() {
    run.toggle();
    if (run.playing) _sonify();
    revision.value++;
  }

  void seek(double value) {
    final previous = run.index;
    run.seek(value);
    if (previous != run.index) _sonify();
    revision.value++;
  }

  void changeSpeed() {
    run.speed = run.speed == 2 ? .5 : run.speed * 2;
    revision.value++;
  }

  @override
  void update(double dt) {
    if (run.update(dt)) {
      _sonify();
      revision.value++;
    }
  }

  void _sonify() {
    final frame = run.frame;
    final previous = run.index == 0 ? null : run.cycles[run.index - 1];
    Cue cue;
    if (frame.branchTaken != null && previous?.branchTaken == null) {
      cue = run.mispredicted ? Cue.flush : Cue.predict;
    } else if (frame.transfers.isNotEmpty) {
      // The selected load runs on Core A. Its request takes precedence
      // over the other core's concurrent cold read and return traffic.
      // The simulator emits Core B's background transfer first.
      final packet = frame.transfers.last;
      cue = switch (packet.kind) {
        Packet.invalidate => Cue.invalidate,
        Packet.ack => Cue.ack,
        Packet.data => Cue.fabric,
        Packet.request => switch (packet.to) {
          Unit.l1a => run.source == Source.l1 ? Cue.l1 : Cue.miss,
          Unit.l2a => run.source == Source.l2 ? Cue.l2 : Cue.miss,
          Unit.l3a => run.source == Source.l3 ? Cue.l3 : Cue.miss,
          Unit.l1b || Unit.l2b || Unit.l3b => Cue.miss,
          Unit.ram => Cue.ram,
          _ => Cue.fabric,
        },
      };
    } else if (frame.retired.length > (previous?.retired.length ?? 0)) {
      cue = Cue.retire;
    } else {
      cue = switch (frame.states.first) {
        StateAtCycle.fetch => Cue.fetch,
        StateAtCycle.decode => Cue.decode,
        _ => Cue.execute,
      };
    }
    sound.play(cue, automatic: true);
  }

  static const width = 360.0, height = 404.0;
  static final _messageColors = [
    sky,
    MetricScale.traffic.colors.last,
    pink,
    mint,
  ];
  static const _messageLabels = ['Read', 'Data', 'Invalidate', 'Ack'];
  static final _runningLabels = List.generate(
    Op.values.length + 1,
    (i) => '$i running',
  );
  static const _states = [
    '—',
    'Fetch',
    'Decode',
    'Dispatch',
    'Waiting',
    'Running',
    'Ready',
    'Flushed',
    'Retired',
  ];
  static const _coords = [
    Offset(45, 52),
    Offset(104, 52),
    Offset(153, 52),
    Offset(202, 52),
    Offset(264, 91),
    Offset(327, 91),
    Offset(202, 130),
    Offset(153, 130),
    Offset(104, 130),
    Offset(45, 130),
  ];
  static const _names = [
    'A',
    'L1',
    'L2',
    'L3',
    'Fabric',
    'RAM',
    'L3',
    'L2',
    'L1',
    'B',
  ];
  static const _coherence = ['Invalid', 'Shared', 'Modified'];
  final _paint = Paint()..strokeCap = StrokeCap.round;
  final _path = Path();
  final _labels = <String, TextPainter>{};
  late List<List<String>> _outputs;
  late List<String> _ram;
  late List<List<String>> _copies;
  final _node = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-17, -14, 17, 14),
    const Radius.circular(6),
  );
  final _core = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-27, -14, 27, 14),
    const Radius.circular(6),
  );

  void _prepareLabels() {
    void add(String text, [double font = 11]) {
      if (_labels.containsKey(text)) return;
      _labels[text] = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: mono,
            color: ink,
            fontWeight: FontWeight.w600,
            fontSize: font,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    for (final word in _names) {
      add(word);
    }
    for (final word in ['CCD 1', 'CCD 2', ..._messageLabels]) {
      add(word, 10);
    }
    for (final word in _coherence) {
      add(word, 10);
    }
    for (final op in Op.values) {
      add(op.code, 12);
    }
    for (int i = 0; i < _states.length; i++) {
      add(_states[i]);
    }
    add('Spec.');
    add('?');
    for (final word in [
      'CORE A',
      'STATE',
      'VALUE',
      'CYCLES',
      ..._runningLabels,
    ]) {
      add(word, 10);
    }
    _outputs = [];
    _copies = [];
    _ram = [];
    for (final cycle in run.cycles) {
      final values = <String>[];
      for (final op in Op.values) {
        final value = cycle.values[op.index];
        final output = value == null
            ? ''
            : op == Op.branch
            ? (value == 1 ? 'Yes' : 'No')
            : '$value';
        values.add(output);
        add(output, 12);
      }
      _outputs.add(values);
      final memory = 'X=${cycle.memory}';
      _ram.add(memory);
      add(memory, 11);
      final copies = [
        'A  ${cycle.firstValue ?? "–"}',
        'B  ${cycle.secondValue ?? "–"}',
      ];
      _copies.add(copies);
      for (final word in copies) {
        add(word, 12);
      }
    }
  }

  @override
  Color backgroundColor() => panel;

  void _word(Canvas c, String s, double x, double y, {bool left = false}) {
    final label = _labels[s]!;
    c.save();
    c.translate(left ? x : x - label.width / 2, y - label.height / 2);
    label.paint(c, Offset.zero);
    c.restore();
  }

  void _line(
    Canvas c,
    double x,
    double y,
    double u,
    double v,
    Color color,
    double stroke,
  ) {
    _path
      ..reset()
      ..moveTo(x, y)
      ..lineTo(u, v);
    c.drawPath(
      _path,
      _paint
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = stroke,
    );
  }

  void _dot(Canvas c, double x, double y, double radius, Color color) {
    c.save();
    c.translate(x, y);
    c.drawCircle(
      Offset.zero,
      radius,
      _paint
        ..color = color
        ..style = PaintingStyle.fill,
    );
    c.restore();
  }

  // The same shape travels on the bus and appears beside its legend entry.
  void _symbol(
    Canvas c,
    Packet type,
    double x,
    double y, {
    bool active = true,
  }) {
    final color = active ? _messageColors[type.index] : panel;
    if (type == Packet.request) {
      _dot(c, x, y, 5, ink);
      _dot(c, x, y, 3.5, color);
      return;
    }
    if (type == Packet.data) {
      c.save();
      c.translate(x, y);
      const square = Rect.fromLTRB(-4.5, -4.5, 4.5, 4.5);
      c.drawRect(
        square,
        _paint
          ..style = PaintingStyle.fill
          ..color = color,
      );
      c.drawRect(
        square,
        _paint
          ..style = PaintingStyle.stroke
          ..color = ink
          ..strokeWidth = 1.5,
      );
      c.restore();
      return;
    }
    _dot(c, x, y, 6, color);
    if (type == Packet.invalidate) {
      _line(c, x - 3.5, y - 3.5, x + 3.5, y + 3.5, ink, 2);
      _line(c, x - 3.5, y + 3.5, x + 3.5, y - 3.5, ink, 2);
    } else {
      _line(c, x - 4, y, x - 1, y + 3, ink, 2);
      _line(c, x - 1, y + 3, x + 4, y - 3, ink, 2);
    }
  }

  void _packet(Canvas c, Transfer msg) {
    final start = _coords[msg.from.index], end = _coords[msg.to.index];

    final corner =
        (msg.from == Unit.coreA || msg.from == Unit.coreB) &&
        msg.to == Unit.fabric;
    final reverse =
        (msg.to == Unit.coreA || msg.to == Unit.coreB) &&
        msg.from == Unit.fabric;
    // Coherence travels along the central bus, separate from the cache lookups.
    for (int k = 4; k >= 0; k--) {
      final p = (run.fraction - .042 * k).clamp(0.0, 1.0);
      double x, y;
      if (corner || reverse) {
        final f = reverse ? 1 - p : p;
        x = 45 + 219 * ((f - .15) / .85).clamp(0.0, 1.0);
        final origin = corner ? start.dy : end.dy;
        y = origin + (91 - origin) * min(1.0, f / .15);
      } else {
        x = start.dx + (end.dx - start.dx) * p;
        y = start.dy + (end.dy - start.dy) * p;
      }
      // A port below each label keeps values visible at exact cycle boundaries.
      y += 10;
      if (k == 0) {
        _symbol(c, msg.kind, x, y);
      } else {
        _dot(c, x, y, 2.7 - k * .48, ink);
      }
    }
  }

  void _network(Canvas c, Cycle cycle) {
    c.drawRRect(
      _board,
      _paint
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    const track = ink;
    var packets = 0;
    for (int row = 0; row < 2; row++) {
      final y = row == 0 ? 52.0 : 130.0;
      c.save();
      c.translate(10, y - 21);
      c.drawRRect(
        _island,
        _paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = ink,
      );
      c.restore();
      _line(c, 45, y + 10, 202, y + 10, track, 2);
      _line(c, 202, y + 10, 264, 101, track, 2);
      final titleY = row == 0 ? 17.0 : 165.0;
      _word(c, row == 0 ? 'CCD 1' : 'CCD 2', 36, titleY);
      final state = row == 0 ? cycle.first : cycle.second;
      _word(c, _coherence[state.index], 182, titleY);
      if (state != LineState.invalid) {
        _line(c, 154, titleY + 7, 210, titleY + 7, ink, 1);
      }
    }
    _line(c, 45, 62, 45, 140, track, 2);
    _line(c, 45, 101, 327, 101, track, 2);
    for (int i = 0; i < _coords.length; i++) {
      final p = _coords[i];
      final core = i == 0 || i == 9;
      final cacheA = i >= 1 && i <= 3, cacheB = i >= 6 && i <= 8;
      final valid =
          (cacheA && cycle.aCache[i - 1] != null) ||
          (cacheB && cycle.bCache[8 - i] != null);
      c.save();
      c.translate(p.dx, p.dy);
      final shape = core || i == 4 || i == 5 ? _core : _node;
      double stroke = 1.35;
      bool miss = false;
      for (int j = 0; j < cycle.transfers.length; j++) {
        final packet = cycle.transfers[j];
        if (packet.to.index != i && packet.from.index != i) continue;
        packets |= 1 << packet.kind.index;
        final incoming = packet.to.index == i;
        if (incoming &&
            packet.kind == Packet.request &&
            (cacheA || cacheB) &&
            !valid) {
          miss = true;
        }
        stroke = max(
          stroke,
          2.4 + (incoming ? run.fraction : 1 - run.fraction),
        );
      }
      c.drawRRect(
        shape,
        _paint
          ..style = PaintingStyle.fill
          ..color = miss
              ? pink
              : valid
              ? mint
              : stroke > 2
              ? butter
              : panel,
      );
      c.drawRRect(
        shape,
        _paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = ink,
      );
      if (valid) _line(c, -9, 7, 9, 7, ink, 2);
      if (miss) {
        _line(c, 8, -10, 14, -4, ink, 1.6);
        _line(c, 8, -4, 14, -10, ink, 1.6);
      }
      c.restore();
      _word(
        c,
        core ? _copies[run.index][i == 0 ? 0 : 1] : _names[i],
        p.dx,
        p.dy,
      );
    }
    _word(c, _ram[run.index], 327, 116);

    for (int j = 0; j < cycle.transfers.length; j++) {
      _packet(c, cycle.transfers[j]);
    }
    for (int i = 0; i < 4; i++) {
      final x = const [16.0, 99.0, 179.0, 293.0][i];
      final active = packets & (1 << i) != 0;
      _symbol(c, Packet.values[i], x, 197, active: active);
      if (active) {
        _line(
          c,
          x + 9,
          205,
          x + 9 + _labels[_messageLabels[i]]!.width,
          205,
          ink,
          1.6,
        );
      }
      _word(c, _messageLabels[i], x + 9, 197, left: true);
    }
  }

  static final _board = RRect.fromRectAndRadius(
    const Rect.fromLTWH(1, 1, 358, 210),
    const Radius.circular(6),
  );
  static final _island = RRect.fromRectAndRadius(
    const Rect.fromLTWH(0, 0, 220, 42),
    const Radius.circular(6),
  );
  // Stage silhouettes remain distinct without tinting the entire history.
  static const _extent = [0.0, 2.0, 3.0, 4.0, 1.0, 6.5, 5.0, 6.5, 3.0];

  void _timeline(Canvas c, Cycle cycle) {
    _word(c, 'CORE A', 6, 228, left: true);
    // Count the rows in the model, independent of the number of real units.
    int running = 0;
    for (int i = 0; i < cycle.states.length; i++) {
      if (cycle.states[i] == StateAtCycle.run) running++;
    }
    final share = running / cycle.states.length;
    _word(c, _runningLabels[running], 86, 226);
    _line(c, 57, 233, 115, 233, ink, .6);
    if (running > 0) {
      _line(c, 57, 233, 57 + 58 * share, 233, ink, 4);
      _line(
        c,
        57,
        233,
        57 + 58 * share,
        233,
        MetricScale.execution.at(share),
        2.5,
      );
    }
    _word(c, 'STATE', 155, 228);
    _word(c, 'VALUE', 207, 228);
    _word(c, 'CYCLES', 295, 228);
    final pitch = 119 / run.cycles.length;
    for (int i = 0; i < Op.values.length; i++) {
      final y = 249 + i * 23.0;
      _line(c, 6, y - 11, 354, y - 11, ink, .65);
      final op = Op.values[i];
      final stateNow = cycle.states[i];
      final speculative =
          (op == Op.fall || op == Op.taken) &&
          cycle.branchTaken == null &&
          stateNow != StateAtCycle.idle;
      final flushing =
          stateNow == StateAtCycle.flushed &&
          run.index > 0 &&
          run.cycles[run.index - 1].states[i] != StateAtCycle.flushed;
      if (speculative || flushing || stateNow == StateAtCycle.run) {
        _line(
          c,
          12,
          y,
          214,
          y,
          flushing
              ? pink
              : speculative
              ? butter
              : mint,
          19,
        );
      }
      if (speculative) _word(c, '?', 118, y);
      _word(c, op.code, 6, y, left: true);
      if (stateNow == StateAtCycle.flushed) {
        _line(
          c,
          6,
          y,
          6 + 98 * (flushing && run.playing ? .2 + .8 * run.fraction : 1),
          y,
          ink,
          1.6,
        );
      }
      _word(
        c,
        speculative && stateNow == StateAtCycle.ready
            ? 'Spec.'
            : _states[stateNow.index],
        153,
        y,
      );
      _word(c, _outputs[run.index][i], 207, y);
      if (run.fraction > 0 &&
          stateNow != StateAtCycle.idle &&
          stateNow != StateAtCycle.flushed &&
          stateNow != StateAtCycle.retired &&
          stateNow != StateAtCycle.ready) {
        _line(c, 7, y + 8, 7 + 107 * run.fraction, y + 8, ink, 1.8);
      }
      _line(c, 236, y, 354, y, ink, .5);
      for (int j = 0; j <= run.index; j++) {
        final state = run.cycles[j].states[i];
        if (state == StateAtCycle.idle) continue;
        if (j > 0 &&
            (state == StateAtCycle.flushed || state == StateAtCycle.retired) &&
            run.cycles[j - 1].states[i] == state) {
          continue;
        }
        final x = 236 + pitch * j;
        final h = _extent[state.index];
        if (state == StateAtCycle.flushed) {
          _line(c, x - 2, y - h, x + 2, y + h, ink, 1.2);
          _line(c, x - 2, y + h, x + 2, y - h, ink, 1.2);
        } else {
          _line(c, x, y - h, x, y + h, ink, min(3.0, pitch * .65));
        }
      }
    }
    final cursor = 236 + run.position * pitch;
    _dot(c, cursor, 237, 3.5, ink);
    _line(c, cursor, 237, cursor, 399, ink, 1.25);
  }

  @override
  void render(Canvas canvas) {
    final scale = min(size.x / width, size.y / height);
    canvas.save();
    canvas.translate((size.x - width * scale) / 2, 0);
    canvas.scale(scale);
    _network(canvas, run.frame);
    _timeline(canvas, run.frame);
    canvas.restore();
  }

  @override
  void onDispose() {
    for (final p in _labels.values) {
      p.dispose();
    }
    revision.dispose();
    super.onDispose();
  }
}
