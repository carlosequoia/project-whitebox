import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'camera.dart';
import '../audio/sound.dart';
import 'data.dart';
import 'game_lifecycle.dart';
import 'instruction_lab.dart';
import 'labels.dart';
import 'meshes.dart';
import 'palette.dart';
import 'workload.dart';

/// Replay the selected operation on the schematic. Route distances and
/// animation phases carry no timing information about physical pipeline stages.
class InstructionGame extends Game with GameLifecycle {
  InstructionGame(List<Instruction> code) : lab = InstructionLab(code) {
    _pose();
  }
  final InstructionLab lab;
  final orbit = OrbitCamera();
  final mesh = SiliconMesh(Level.core, true);
  final labels = Labels(coreParts);
  final changed = ValueNotifier(0);
  int touches = 0;
  final _xy = Float32List(2);
  final _path = Path();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final _point = Paint()..strokeCap = StrokeCap.round;
  static const _front = [1, 2, 4],
      _integer = [..._front, 5],
      _load = [..._front, 6, 8, 9],
      _l2 = [..._load, 10];

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    orbit.resizeViewport(size.x, size.y);
  }

  void resetView() {
    sound.play(Cue.reset);
    _pose();
  }

  void _pose() {
    orbit
      ..reset()
      ..pitch = 1.24
      ..yaw = -.13
      ..zoom = 1.21;
  }

  void move(double dx, double dy, double factor, bool pan) {
    final old = orbit.zoom;
    orbit.zoom = (old * factor).clamp(.7, 3.4);
    if ((orbit.zoom - old).abs() > .01) {
      sound.play(Cue.focus, automatic: true, strength: .55);
    }
    if (pan) {
      orbit.panX = (orbit.panX * orbit.zoom / old + dx).clamp(
        -size.x * .52,
        size.x * .52,
      );
      orbit.panY = (orbit.panY * orbit.zoom / old + dy).clamp(
        -size.y * .52,
        size.y * .52,
      );
    } else {
      orbit.yaw += dx * .009;
      orbit.pitch = (orbit.pitch - dy * .009).clamp(.6, 1.53);
    }
  }

  void edit(void Function() action) {
    final previous = lab.tick;
    final wasPlaying = lab.playing;
    action();
    if (previous != lab.tick || (!wasPlaying && lab.playing)) _sonify();
    changed.value++;
  }

  void tap(Offset point) {
    final name =
        (_focus == null ? null : labels.pick(point)?.name) ??
        mesh.pick(point.dx, point.dy);
    final block = coreParts.indexWhere((part) => part.name == name);
    if (block < 0) return;
    for (int i = 1; i <= lab.code.length; i++) {
      final row = (lab.row + i) % lab.code.length;
      if (_route(lab.code[row]).contains(block)) {
        final op = lab.plan.ops[row];
        lab.pinned = row;
        lab.seek(block == 10 ? op.start + 1 : op.start);
        _sonify();
        changed.value++;
        return;
      }
    }
  }

  static List<int> _route(Instruction op) => !op.load
      ? _integer
      : op == Instruction.l1
      ? _load
      : _l2;

  @override
  void update(double dt) {
    if (touches == 0 && lab.advance(dt)) {
      _sonify();
      changed.value++;
    }
    mesh.signalTime = lab.position;
  }

  void _sonify() {
    final row = lab.plan.issued[lab.tick];
    if (lab.ended) {
      sound.play(Cue.retire, automatic: true);
    } else if (row >= 0) {
      sound.play(switch (lab.code[row]) {
        Instruction.l1 => Cue.l1,
        Instruction.l2 => Cue.l2,
        Instruction.l3 => Cue.l3,
        Instruction.ram => Cue.ram,
        _ => Cue.execute,
      }, automatic: true);
    }
  }

  @override
  Color backgroundColor() => const Color(0xffffffff);

  @override
  void render(Canvas canvas) {
    orbit.prepare(size.x, size.y, 0);
    final plan = lab.plan;
    final row = lab.row;
    final op = plan.ops[row];
    final phase = plan.phase(row, lab.tick);
    final waiting =
        phase == OpPhase.input ||
        phase == OpPhase.order ||
        phase == OpPhase.slot;
    final visible =
        waiting || phase == OpPhase.issue || phase == OpPhase.running;
    final route = waiting ? _front : _route(op.op);
    // Pause on the destination at a manually selected tick.
    final t = lab.animatingRoute ? min(1.0, lab.fraction * 1.3) : 1.0;
    final distance = waiting
        ? 2.0
        : lab.tick == op.start
        ? t * (op.op.load ? 5 : 3)
        : lab.tick == op.start + 1 && op.op.load
        ? 5 + t
        : (route.length - 1).toDouble();
    final part = visible ? coreParts[route[distance.ceil()]] : null;
    if (part != _focus) {
      _focus = part;
      mesh.focus(part, (part?.repeat ?? 1) > 1 ? 0 : null);
    }
    mesh.draw(canvas, orbit);
    if (!visible) return;
    _path.reset();
    double x = 0, z = 0;
    for (int i = 0; i <= distance.ceil(); i++) {
      final p = coreParts[route[i]];
      final f = i == 0 ? 1.0 : min(1.0, distance - i + 1);
      x += ((p.repeat == 1 ? p.x : SiliconMesh.unitX(p, 0)) - x) * f;
      z += (p.z - z) * f;
      orbit.project(x, mesh.surface, z, _xy, 0);
      if (i == 0) {
        _path.moveTo(_xy[0], _xy[1]);
      } else {
        _path.lineTo(_xy[0], _xy[1]);
      }
    }
    final color = waiting
        ? const Color(0xffbc6000)
        : op.op.load
        ? MetricScale.traffic.colors.last
        : MetricScale.execution.colors.last;
    _point.strokeCap = waiting ? StrokeCap.square : StrokeCap.round;
    canvas.drawPath(
      _path,
      _line
        ..strokeWidth = 5
        ..color = const Color(0xefffffff),
    );
    canvas.drawPath(
      _path,
      _line
        ..strokeWidth = 2
        ..color = color,
    );
    canvas.drawRawPoints(
      PointMode.points,
      _xy,
      _point
        ..strokeWidth = 14
        ..color = const Color(0xffffffff),
    );
    canvas.drawRawPoints(
      PointMode.points,
      _xy,
      _point
        ..strokeWidth = 10
        ..color = color,
    );
    labels.draw(
      canvas,
      orbit,
      mesh,
      size.x,
      size.y,
      part,
      (part?.repeat ?? 1) > 1 ? 0 : null,
    );
  }

  Part? _focus;

  @override
  void onDispose() {
    mesh.dispose();
    labels.dispose();
    changed.dispose();
    super.onDispose();
  }
}
