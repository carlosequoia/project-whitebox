import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'game_lifecycle.dart';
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
    revision.value++;
  }

  void seek(double value) {
    run.seek(value);
    revision.value++;
  }

  void changeSpeed() {
    run.speed = run.speed == 2 ? .5 : run.speed * 2;
    revision.value++;
  }

  @override
  void update(double dt) {
    if (run.update(dt)) revision.value++;
  }

  static const width = 360.0, height = 404.0;
  static const _navy = Color(0xff102745),
      _fog = Color(0xffabc1e4),
      _white = Color(0xffffffff),
      _green = Color(0xff64edce),
      _blue = Color(0xff78baff),
      _gold = Color(0xffffc65a),
      _red = Color(0xffff8182);
  static const _messageColors = [_blue, _gold, _red, _green];
  static const _messageLabels = ['Read', 'Data', 'Invalidate', 'Ack'];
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
  static const _statusColors = [
    0xff95a4b9,
    0xff5371b1,
    0xff7854c5,
    0xff135f86,
    0xffa05c04,
    0xff125bdd,
    0xff007a72,
    0xffc33d54,
    0xff2a655e,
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
    const Radius.circular(5),
  );
  final _core = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-27, -14, 27, 14),
    const Radius.circular(5),
  );

  void _prepareLabels() {
    void add(String text, Color color, [double font = 11]) {
      if (_labels.containsKey(text)) return;
      _labels[text] = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'JetBrains Mono',
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: font,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    for (final word in _names) {
      add(word, _white);
    }
    for (final word in ['CCD 1', 'CCD 2', ..._messageLabels]) {
      add(word, _fog, 10);
    }
    for (final word in _coherence) {
      add(word, _white, 10);
    }
    for (final op in Op.values) {
      add(op.code, _navy, 12);
    }
    for (int i = 0; i < _states.length; i++) {
      add(_states[i], Color(_statusColors[i]));
    }
    add('Spec.', const Color(0xff8a5609));
    for (final word in ['CORE A', 'STATE', 'VALUE', 'CYCLES']) {
      add(word, const Color(0xff576984), 10);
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
        add(output, _navy, 12);
      }
      _outputs.add(values);
      final memory = 'X=${cycle.memory}';
      _ram.add(memory);
      add(memory, _gold, 11);
      final copies = [
        'A  ${cycle.firstValue ?? "–"}',
        'B  ${cycle.secondValue ?? "–"}',
      ];
      _copies.add(copies);
      for (final word in copies) {
        add(word, _white, 12);
      }
    }
  }

  @override
  Color backgroundColor() => _white;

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

  void _packet(Canvas c, Transfer msg) {
    final start = _coords[msg.from.index], end = _coords[msg.to.index];
    final color = _messageColors[msg.kind.index];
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
      if (k == 0) _dot(c, x, y, 4.2, _navy);
      _dot(c, x, y, k == 0 ? 3.4 : 2.7 - k * .48, color);
    }
  }

  void _network(Canvas c, Cycle cycle) {
    c.drawRRect(
      _board,
      _paint
        ..color = _navy
        ..style = PaintingStyle.fill,
    );
    const track = Color(0xff557399);
    for (int row = 0; row < 2; row++) {
      final y = row == 0 ? 52.0 : 130.0;
      c.save();
      c.translate(10, y - 21);
      c.drawRRect(
        _island,
        _paint
          ..style = PaintingStyle.fill
          ..color = const Color(0xff1b385e),
      );
      c.restore();
      _line(c, 45, y + 10, 202, y + 10, track, 2);
      _line(c, 202, y + 10, 264, 101, track, 2);
      final titleY = row == 0 ? 17.0 : 165.0;
      _word(c, row == 0 ? 'CCD 1' : 'CCD 2', 36, titleY);
      final state = row == 0 ? cycle.first : cycle.second;
      _word(c, _coherence[state.index], 182, titleY);
      _dot(
        c,
        146,
        titleY,
        3,
        state == LineState.invalid
            ? _fog
            : state == LineState.shared
            ? _green
            : _gold,
      );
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
      c.drawRRect(
        core || i == 4 || i == 5 ? _core : _node,
        _paint
          ..style = PaintingStyle.fill
          ..color = valid
              ? const Color(0xff07776f)
              : core
              ? const Color(0xff1959bc)
              : const Color(0xff34547d),
      );
      // Show both endpoints even when paused at the start of a packet.
      for (int j = 0; j < cycle.transfers.length; j++) {
        final packet = cycle.transfers[j];
        final incoming = packet.to.index == i;
        if (!incoming && packet.from.index != i) continue;
        c.drawRRect(
          core || i == 4 || i == 5 ? _core : _node,
          _paint
            ..style = PaintingStyle.stroke
            ..strokeWidth =
                1 + 1.6 * (incoming ? run.fraction : 1 - run.fraction)
            ..color = _messageColors[packet.kind.index],
        );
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
      _dot(c, x, 197, 3.5, _messageColors[i]);
      _word(c, _messageLabels[i], x + 9, 197, left: true);
    }
  }

  static final _board = RRect.fromRectAndRadius(
    const Rect.fromLTWH(0, 0, 360, 212),
    const Radius.circular(16),
  );
  static final _island = RRect.fromRectAndRadius(
    const Rect.fromLTWH(0, 0, 220, 42),
    const Radius.circular(8),
  );
  static final _barColors = _bars.map<Color>(Color.new).toList();
  static const _bars = [
    0xffe2e9f3,
    0xff94abe4,
    0xff9674dd,
    0xff52b1cb,
    0xffdfa039,
    0xff2669ee,
    0xff26b7a6,
    0xffea6376,
    0xff85c4b4,
  ];

  void _timeline(Canvas c, Cycle cycle) {
    _word(c, 'CORE A', 6, 228, left: true);
    _word(c, 'STATE', 155, 228);
    _word(c, 'VALUE', 207, 228);
    _word(c, 'CYCLES', 295, 228);
    final pitch = 119 / run.cycles.length;
    for (int i = 0; i < Op.values.length; i++) {
      final y = 249 + i * 23.0;
      _line(c, 6, y - 11, 354, y - 11, const Color(0xffe4ebf4), 1);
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
              ? const Color(0xffffe0e2)
              : speculative
              ? const Color(0xfffff0ce)
              : const Color(0xffe6f1ff),
          19,
        );
      }
      _word(c, op.code, 6, y, left: true);
      if (stateNow == StateAtCycle.flushed) {
        _line(
          c,
          6,
          y,
          6 + 98 * (flushing && run.playing ? .2 + .8 * run.fraction : 1),
          y,
          const Color(0xffc33d54),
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
        _line(
          c,
          7,
          y + 8,
          7 + 107 * run.fraction,
          y + 8,
          _barColors[stateNow.index],
          1.8,
        );
      }
      _line(c, 236, y, 354, y, const Color(0xffeef2f8), 6);
      for (int j = 0; j <= run.index; j++) {
        final state = run.cycles[j].states[i];
        if (state == StateAtCycle.idle) continue;
        if (j > 0 &&
            (state == StateAtCycle.flushed || state == StateAtCycle.retired) &&
            run.cycles[j - 1].states[i] == state) {
          continue;
        }
        final x = 236 + pitch * j;
        _line(c, x, y - 4, x, y + 4, _barColors[state.index], pitch * .82);
      }
    }
    final cursor = 236 + run.position * pitch;
    _line(c, cursor, 237, cursor, 399, const Color(0xff173c7a), 1.25);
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
