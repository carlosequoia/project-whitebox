import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:flame/game.dart';

import 'camera.dart';
import 'data.dart';
import 'labels.dart';
import 'flow.dart';
import 'meshes.dart';

class ExplorerScene extends Game {
  final orbit = OrbitCamera();
  Labels labels = Labels(packageParts);
  Mesh mesh = packageMesh();
  final _shadow = Paint()
    ..color = const Color(0x3323374c)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
  Rect _oval = Rect.zero;
  double _radius = 0;
  int touches = 0;
  double _time = 0;
  bool spinning = true;
  final changed = ValueNotifier(0);
  final trail = <Part>[];
  Level get level => trail.isEmpty ? Level.package : trail.last.inside!;
  static final _layers = [packageParts[0], ...dies, packageParts[1]];
  bool expanded = false;
  double _spread = 0;
  List<Part> get parts => expanded ? _layers : partsFor(level);
  Part? selected;
  final _projected = Float32List(2);
  double _remaining = 0;
  double _targetZoom = 1,
      _targetPitch = 0,
      _targetYaw = 0,
      _targetX = 0,
      _targetY = 0;

  FlowTrace? flow;
  void _setLayers(bool visible) {
    expanded = visible;
    labels.dispose();
    labels = Labels(parts);
  }

  void toggleLayers() {
    if (level != Level.package || flow != null) return;
    _setLayers(!expanded);
    selected = null;
    spinning = false;
    _targetZoom = expanded ? .84 : 1;
    _targetPitch = expanded ? .385 : .77;
    _targetYaw = expanded ? -.18 : -.58;
    _targetX = _targetY = 0;
    _remaining = .65;
    changed.value++;
  }

  void showFlow(bool visible) {
    if (visible == (flow != null)) return;
    flow?.dispose();
    flow = visible ? FlowTrace() : null;
    reset();
  }

  bool _fitBoard = true;

  void _followStep() {
    _fitBoard = true;
    final index = flow!.step;
    _targetYaw = 0;
    _targetPitch = 1.41;
    _targetZoom = .925;
    final span = min(size.x, size.y);
    _targetX = -FlowTrace.x(index) * span * .034;
    // Keep the opposite row visible even on a short or square viewport.
    final margin = (size.y - span) * .5 + span * .016;
    _targetY =
        (-FlowTrace.z(index) * span * .024).clamp(-margin, margin) -
        span * .016;
    _remaining = .55;
  }

  void togglePlay() {
    flow!.toggle();
    if (flow!.playing) _followStep();
    changed.value++;
  }

  void nextStep() => selectStep((flow!.step + 1) % stages.length);

  void selectStep(int index) {
    flow!.seek(index);
    _followStep();
    changed.value++;
  }

  void changeSpeed() {
    final trace = flow!;
    trace.speed = trace.speed == 2 ? .5 : trace.speed * 2;
    changed.value++;
  }

  void tap(Offset point) {
    final trace = flow;
    if (trace != null) {
      final name = trace.mesh.pick(point.dx, point.dy);
      final i = stages.indexWhere((s) => s.$1 == name);
      if (i >= 0) {
        selectStep(i);
      }
      return;
    }
    final tag = labels.pick(point);
    if (tag != null) {
      select(tag);
      return;
    }
    final name = mesh.pick(point.dx, point.dy);
    for (final p in parts) {
      if (name == p.name) {
        select(p);
        return;
      }
    }
    reset();
  }

  void select(Part part) {
    if (expanded && dies.contains(part)) {
      trail.add(packageParts.first);
      _loadLevel();
    } else if (expanded) {
      _setLayers(false);
    }
    selected = part;
    spinning = false;
    _targetPitch = part == packageParts.last ? -1.12 : 1.15;
    _targetYaw = -.19;
    _targetZoom = level == Level.package ? 1.16 : 1.48;
    final target = OrbitCamera()
      ..pitch = _targetPitch
      ..yaw = _targetYaw
      ..zoom = _targetZoom
      ..prepare(size.x, size.y, 0);
    target.project(part.x, 0, part.z, _projected, 0);
    _targetX = size.x / 2 - _projected[0];
    _targetY = size.y / 2 - _projected[1];
    _remaining = .46;
    changed.value++;
  }

  void enter() {
    final part = selected;
    if (part == null || part.inside == null) return;
    trail.add(part);
    _loadLevel();
  }

  void back() {
    if (flow != null) {
      showFlow(false);
      return;
    }
    if (selected != null) {
      reset();
      return;
    }
    if (trail.isNotEmpty) goTo(trail.length - 1);
  }

  void goTo(int index) {
    trail.removeRange(index, trail.length);
    _loadLevel();
  }

  void _loadLevel() {
    expanded = false;
    _spread = 0;
    labels.dispose();
    labels = Labels(parts);
    mesh = modelFor(level);
    reset();
  }

  @override
  void onDispose() {
    labels.dispose();
    flow?.dispose();
    changed.dispose();
    super.onDispose();
  }

  @override
  Color backgroundColor() => const Color(0xffffffff);

  void reset() {
    if (expanded) _setLayers(false);
    _spread = 0;
    if (mesh is PackageMesh) (mesh as PackageMesh).spread = 0;
    orbit.reset();
    selected = null;
    spinning = level == Level.package;
    if (!spinning) {
      orbit.pitch = 1.12;
      orbit.yaw = -.21;
    }
    if (flow != null) {
      spinning = false;
      orbit.yaw = 0;
      orbit.pitch = 1.41;
      orbit.zoom = .90;
    }
    _remaining = 0;
    if (flow != null) _followStep();
    changed.value++;
  }

  void move(double dx, double dy, double factor, bool pan) {
    _remaining = 0;
    spinning = false;
    orbit.zoom = (orbit.zoom * factor).clamp(.65, 2.8);
    if (pan) {
      _fitBoard = false;
      orbit.panX = (orbit.panX + dx).clamp(-size.x * .43, size.x * .43);
      orbit.panY = (orbit.panY + dy).clamp(-size.y * .43, size.y * .43);
    } else {
      orbit.yaw += dx * .009;
      orbit.pitch = (orbit.pitch - dy * .009).clamp(
        expanded
            ? .32
            : flow == null
            ? -1.53
            : 1.05,
        expanded ? .7 : 1.53,
      );
    }
  }

  @override
  void update(double dt) {
    if (flow?.tick(dt) ?? false) {
      _followStep();
      changed.value++;
    }
    if (touches > 0) return;
    _time += dt;
    if (spinning) orbit.yaw += dt * .085;
    final target = expanded ? 1.0 : 0.0;
    if (_spread != target && mesh is PackageMesh) {
      _spread = (_spread + (expanded ? 1 : -1) * dt / .65).clamp(0.0, 1.0);
      (mesh as PackageMesh).spread = _spread * _spread * (3 - 2 * _spread);
    }
    if (_remaining > 0) {
      final fraction = min(1.0, dt / _remaining);
      // Ease out along the shortest arc, independently of the frame rate.
      final t = 1 - (1 - fraction) * (1 - fraction) * (1 - fraction);
      orbit.panX += (_targetX - orbit.panX) * t;
      orbit.panY += (_targetY - orbit.panY) * t;
      orbit.pitch += (_targetPitch - orbit.pitch) * t;
      orbit.yaw += ((_targetYaw - orbit.yaw + pi) % (2 * pi) - pi) * t;
      orbit.zoom += (_targetZoom - orbit.zoom) * t;
      _remaining = max(0, _remaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final span = min(size.x, size.y);
    orbit.prepare(
      size.x,
      size.y,
      flow == null ? sin(_time * 1.55) * span * .012 : 0,
    );
    if (flow != null) {
      final fit = _fitBoard ? orbit.fitBoard(size.x, size.y) : 1.0;
      flow!.draw(canvas, orbit, span * fit);
      return;
    }
    canvas.save();
    canvas.translate(
      size.x / 2 + orbit.panX,
      size.y / 2 +
          orbit.panY +
          span *
              (.105 + .26 * sin(orbit.pitch).abs() + .27 * _spread) *
              orbit.zoom,
    );
    final radius = span * orbit.zoom;
    if (_radius != radius) {
      _radius = radius;
      _oval = Rect.fromLTRB(
        -radius * .31,
        -radius * .038,
        radius * .31,
        radius * .038,
      );
    }
    canvas.drawOval(_oval, _shadow);
    canvas.restore();
    mesh.draw(canvas, orbit);
    labels.draw(canvas, orbit, mesh, size.x, size.y, selected);
  }
}
