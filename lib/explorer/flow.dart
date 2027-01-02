import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'camera.dart';
import 'data.dart';
import 'meshes.dart';
import 'palette.dart';
import 'stage_animation.dart';

/// Four rows of two on-chip blocks, with DRAM outside the upper edge.
class FlowTrace {
  FlowTrace() {
    mesh.box('', 0, -.14, .77, 6.46, .26, 6.05, lavender.toARGB32(), 0);
    for (int i = 0; i < stages.length; i++) {
      mesh.box(
        stages[i].$1,
        x(i),
        .07,
        z(i),
        2.40,
        .16,
        1.02,
        i == 0 ? sky.toARGB32() : panel.toARGB32(),
        1,
      );
      _text.add(label(stages[i].$1, 13));
    }
    mesh.seal();
    mesh.savePose();
  }

  static TextPainter label(String s, double size) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: mono,
        fontSize: size,
        height: 1,
        color: ink,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final mesh = Mesh();
  final _text = <TextPainter>[];
  final _cpu = label('CPU', 11);
  final _screen = Float32List(4);
  final _size = Float64List(stages.length)..fillRange(0, stages.length, 1);
  final _path = Path();
  final _ink = Paint()..strokeCap = StrokeCap.round;
  final _animation = StageAnimation();
  static const secondsPerStep = 6.0;
  bool playing = false;
  int step = 0;
  double progress = 0, speed = 1;
  double _time = 0;
  bool _paused = false;
  final _phase = Float64List(stages.length);

  static double x(int i) => i % 4 == 0 || i % 4 == 1 ? -1.6 : 1.6;
  static double z(int i) => ((i + 1) ~/ 2 - 2) * 1.55;

  void seek(int index) {
    playing = false;
    _paused = false;
    progress = 0;
    step = index;
    _time = 0;
    _phase[step] = 0;
  }

  void toggle() {
    if (!playing && step == stages.length - 1) seek(0);
    if (!playing && !_paused && step != stages.length - 1) progress = _time;
    playing = !playing;
    _paused = !playing;
  }

  bool tick(double dt, {bool reducedMotion = false}) {
    final start = step;
    if (playing) {
      progress += dt * speed / secondsPerStep;
      while (progress >= 1 && step < stages.length - 1) {
        progress--;
        step++;
      }
      if (step == stages.length - 1) seek(step);
    }
    // Reduced motion skips previews. Play still gets the full lesson clock.
    if (!_paused && (playing || !reducedMotion)) {
      _time = playing
          ? progress
          : step == start
          ? (_time + dt * speed / secondsPerStep) % 1
          : 0;
      _phase[step] = _time;
    }
    final ease = reducedMotion ? 1.0 : 1 - exp(-dt * 9);
    for (int i = 0; i < _size.length; i++) {
      final target = i == step ? 1.19 : 1.0;
      if (target == _size[i]) continue;
      _size[i] = (target - _size[i]).abs() < .001
          ? target
          : _size[i] + (target - _size[i]) * ease;
      mesh.scalePart(stages[i].$1, _size[i]);
    }
    return start != step;
  }

  void _arrow(Canvas c, OrbitCamera cam, int i, double scale) {
    final j = i + 1;
    final dx = (x(j) - x(i)).sign, dz = (z(j) - z(i)).sign;
    // End at the edge of the raised plane so text and arrows never compete.
    cam.project(
      x(i) + dx * 1.15 * _size[i],
      .19,
      z(i) + dz * .45 * _size[i],
      _screen,
      0,
    );
    cam.project(
      x(j) - dx * 1.15 * _size[j],
      .19,
      z(j) - dz * .45 * _size[j],
      _screen,
      2,
    );
    final vx = _screen[2] - _screen[0], vy = _screen[3] - _screen[1];
    final length = sqrt(vx * vx + vy * vy);
    final tip = min(length * .40, 7 * scale);
    c.save();
    c.translate(_screen[0], _screen[1]);
    c.rotate(atan2(vy, vx));
    _path
      ..reset()
      ..moveTo(0, 0)
      ..lineTo(length, 0)
      ..moveTo(length - tip, -tip * .62)
      ..lineTo(length, 0)
      ..lineTo(length - tip, tip * .62);
    _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * scale
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      _path,
      _ink
        ..color = panel
        ..strokeWidth = 4.5 * scale,
    );
    c.drawPath(
      _path,
      _ink
        ..strokeWidth = (i <= step ? 2.5 : 1.2) * scale
        ..color = ink,
    );
    if (i == step) {
      final transfer = playing ? progress : _time;
      c.translate(length * ((transfer - .76) / .24).clamp(0.0, 1.0), 0);
      c.drawCircle(
        Offset.zero,
        4 * scale,
        _ink
          ..style = PaintingStyle.fill
          ..color = i < 6
              ? MetricScale.traffic.colors.last
              : MetricScale.execution.colors.last,
      );
      c.drawCircle(
        Offset.zero,
        4 * scale,
        _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * scale
          ..color = ink,
      );
    }
    c.restore();
  }

  void draw(Canvas canvas, OrbitCamera camera, double span) {
    final scale = span * camera.zoom / 390;
    mesh.draw(canvas, camera);
    camera.project(0, .01, -2.03, _screen, 0);
    canvas.save();
    canvas.translate(_screen[0], _screen[1]);
    canvas.scale(scale);
    canvas.drawRRect(
      _badge,
      _ink
        ..style = PaintingStyle.fill
        ..color = sky,
    );
    canvas.drawRRect(
      _badge,
      _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ink,
    );
    canvas.translate(-_cpu.width / 2, -_cpu.height / 2);
    _cpu.paint(canvas, Offset.zero);
    canvas.restore();

    for (int i = 0; i < stages.length; i++) {
      camera.project(x(i), .15, z(i), _screen, 0);
      canvas.save();
      canvas.translate(_screen[0], _screen[1]);
      canvas.scale(scale * _size[i]);
      final weight = ((_size[i] - 1) / .19).clamp(0.0, 1.0);
      if (weight > .005) {
        canvas.save();
        canvas.scale(1, weight);
        canvas.drawRRect(
          _active,
          _ink
            ..style = PaintingStyle.fill
            ..color = butter,
        );
        canvas.drawRRect(
          _active,
          _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = ink,
        );
        canvas.save();
        canvas.translate(-48, -10);
        canvas.scale(.30);
        _animation.draw(canvas, i, _phase[i]);
        canvas.restore();
        canvas.restore();
        canvas.translate(0, -13 * weight);
      }
      final text = _text[i];
      final fit = min(1.0, 96 / text.width);
      canvas.scale(fit);
      canvas.translate(-text.width / 2, -text.height / 2);
      text.paint(canvas, Offset.zero);
      canvas.restore();
    }
    for (int i = 0; i < stages.length - 1; i++) {
      _arrow(canvas, camera, i, scale);
    }
  }

  static final _badge = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-17, -8, 17, 8),
    const Radius.circular(6),
  );
  static final _active = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-50, -22, 50, 22),
    const Radius.circular(6),
  );

  void dispose() {
    for (final text in _text) {
      text.dispose();
    }
    _animation.dispose();
    _cpu.dispose();
  }
}
