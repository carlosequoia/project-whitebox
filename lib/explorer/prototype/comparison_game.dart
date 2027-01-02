import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../audio/sound.dart';
import '../camera.dart';
import '../meshes.dart';
import 'materials.dart';
import 'package_model.dart';

enum PackagePose { package, layers, underside }

/// All renderers share one orbit and one input path. The production game
/// deliberately never imports this lab.
class ComparisonGame extends Game {
  bool refined = true;
  double pixelRatio = 1;

  final orbit = OrbitCamera();
  final _baseline = packageMesh();
  final changed = ValueNotifier(0);
  final _material = Paint();
  final _shadow = Paint()
    ..color = const Color(0x350f243e)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
  Rect _shadowRect = Rect.zero;
  double _lastRadius = 0;
  FragmentShader? _shader;
  Image? _atlas;
  PackageModel? model;
  static const _fixedPose = bool.fromEnvironment('LAB_FIXED_POSE');
  bool prototype = true, spinning = !_fixedPose;
  int touches = 0;
  String? selection;
  String? error;
  double light = .63;
  PackagePose pose = PackagePose.package;
  double _time = 0, _spread = 0, _move = 0;
  double _pitch = .77, _zoom = 1, _panX = 0, _panY = 0;
  double _elapsed = 0;
  int _frames = 0;
  double? interval;
  Rect _bounds = Rect.zero;
  bool _disposed = false;

  @override
  Color backgroundColor() => const Color(0xffffffff);

  @override
  Future<void> onLoad() async {
    try {
      final bytes = await rootBundle.load('assets/prototype/ryzen.glb');
      model = PackageModel.decode(bytes);
      final program = await FragmentProgram.fromAsset(
        'assets/prototype/package.frag',
      );
      if (_disposed) return;
      final shader = _shader = program.fragmentShader();
      final values = model!.uniforms;
      for (int i = 0; i < values.length; i++) {
        shader.setFloat(12 + i, values[i]);
      }
      _atlas = buildMaterials(model!);
      shader.setImageSampler(0, _atlas!);
      _material.shader = shader;
    } catch (e) {
      if (_disposed) return;
      debugPrint('Package preview unavailable: $e');
      error = 'Shader unavailable. Showing Revision 9.';
      prototype = false;
    }
    if (!_disposed) changed.value++;
  }

  void _restartSample() {
    _frames = 0;
    _elapsed = 0;
    interval = null;
    changed.value++;
  }

  void compare(bool useShader, {bool refine = false}) {
    if (error != null && useShader) return;
    sound.play(Cue.toggle);
    prototype = useShader;
    refined = useShader && refine;
    _restartSample();
  }

  void show(PackagePose target) {
    if (target != pose) {
      sound.play(switch (target) {
        PackagePose.package => Cue.lock,
        PackagePose.layers => Cue.expand,
        PackagePose.underside => Cue.relay,
      });
    }
    pose = target;
    _pitch = orbit.pitch;
    _zoom = orbit.zoom;
    _panX = orbit.panX;
    _panY = orbit.panY;
    _move = 1;
    selection = null;
    _restartSample();
  }

  void reset() {
    if (pose == PackagePose.package) sound.play(Cue.reset);
    orbit.reset();
    light = .63;
    spinning = !_fixedPose;
    show(PackagePose.package);
  }

  void toggleSpin() {
    spinning = !spinning;
    _restartSample();
  }

  void move(double dx, double dy, double factor, bool pan) {
    if (spinning) {
      spinning = false;
      changed.value++;
    }
    _move = 0;
    final old = orbit.zoom;
    orbit.zoom = (old * factor).clamp(.62, 2.65);
    if ((orbit.zoom - old).abs() > .01) {
      sound.play(Cue.focus, automatic: true, strength: .55);
    }
    if (pan) {
      orbit.panX = (orbit.panX * orbit.zoom / old + dx).clamp(
        -size.x * .7,
        size.x * .7,
      );
      orbit.panY = (orbit.panY * orbit.zoom / old + dy).clamp(
        -size.y * .7,
        size.y * .7,
      );
    } else {
      orbit.yaw += dx * .009;
      orbit.pitch = (orbit.pitch - dy * .009).clamp(-1.51, 1.51);
    }
  }

  double get _span => math.min(size.x, size.y);
  double get _bob => _fixedPose ? 0 : math.sin(_time * 1.55) * _span * .012;
  double get _dieLift => _spread == 0 ? 0 : _baseline.dieLift;

  void tap(Offset point) {
    final focal = _span * 1.98 * orbit.zoom;
    if (focal <= 0) return;
    selection = prototype
        ? model?.hit(
            orbit,
            (point.dx - size.x / 2 - orbit.panX) / focal,
            (point.dy - size.y / 2 - orbit.panY - _bob) / focal,
            _baseline.lidLift,
            _baseline.boardLift,
            _dieLift,
            refined: refined,
          )
        : _baseline.pick(point.dx, point.dy);
    if (selection != null) sound.play(Cue.select);
    changed.value++;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _bounds = Rect.fromLTWH(0, 0, size.x, size.y);
  }

  @override
  void update(double dt) {
    if (dt <= 0) return;
    if (touches == 0) _animate(dt);
    _elapsed += dt;
    _frames++;
    if (_frames == 60) {
      interval = _elapsed * 1000 / _frames;
      _frames = 0;
      _elapsed = 0;
      changed.value++;
    }
  }

  void _animate(double dt) {
    _time += dt;
    if (spinning) orbit.yaw += dt * .24;
    final expanded = pose == PackagePose.layers;
    final spread = (_spread + (expanded ? 1 : -1) * dt / .68).clamp(0.0, 1.0);
    if (spread != _spread) {
      _spread = spread;
      _baseline.spread = spread * spread * (3 - 2 * spread);
    }
    if (_move > 0) {
      _move = math.max(0, _move - dt / .68);
      final t = _move * _move * (3 - 2 * _move);
      final target = expanded
          ? .37
          : pose == PackagePose.underside
          ? -1.2
          : .77;
      orbit
        ..pitch = _pitch * t + target * (1 - t)
        ..zoom = _zoom * t + (expanded ? .88 : 1.0) * (1 - t)
        ..panX = _panX * t
        ..panY = _panY * t;
    }
    _baseline.signalTime = _time;
  }

  @override
  void render(Canvas canvas) {
    final span = _span;
    if (span <= 0) return;
    final cx = size.x / 2 + orbit.panX, cy = size.y / 2 + orbit.panY;
    final radius = span * orbit.zoom;
    canvas.save();
    canvas.translate(
      cx,
      cy + radius * (.105 + .26 * math.sin(orbit.pitch).abs() + .27 * _spread),
    );
    if (radius != _lastRadius) {
      _lastRadius = radius;
      _shadowRect = Rect.fromLTRB(
        -radius * .31,
        -radius * .038,
        radius * .31,
        radius * .038,
      );
    }
    canvas.drawOval(_shadowRect, _shadow);
    canvas.restore();
    final shader = _shader;
    if (!prototype || shader == null) {
      orbit.prepare(size.x, size.y, _bob);
      _baseline.draw(canvas, orbit);
      return;
    }
    // Keep the original renderer's logical-pixel sampling for comparisons.
    final pixelSize = refined ? 1 / math.max(1.0, pixelRatio) : 1.0;
    shader
      ..setFloat(0, cx)
      ..setFloat(1, cy + _bob)
      ..setFloat(2, radius * 1.98)
      ..setFloat(3, OrbitCamera.distance)
      ..setFloat(4, math.cos(orbit.yaw))
      ..setFloat(5, math.sin(orbit.yaw))
      ..setFloat(6, math.cos(orbit.pitch))
      ..setFloat(7, math.sin(orbit.pitch))
      ..setFloat(8, _baseline.lidLift)
      ..setFloat(9, _baseline.boardLift)
      ..setFloat(10, _dieLift)
      ..setFloat(11, light)
      ..setFloat(39, .42 * pixelSize * OrbitCamera.distance / (radius * 1.98))
      ..setFloat(56, refined ? 1 : 0)
      ..setFloat(57, pixelSize);
    canvas.drawRect(_bounds, _material);
  }

  @override
  void onDispose() {
    _disposed = true;
    _material.shader = null;
    _shader?.dispose();
    _atlas?.dispose();
    _baseline.dispose();
    changed.dispose();
    super.onDispose();
  }
}
