import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;

import 'camera.dart';
import 'data.dart';
import 'meshes.dart';
import 'prototype/materials.dart';
import 'prototype/package_model.dart';

/// Owned by the explorer, so returning from silicon reuses the shader and atlas.
class PackageFinish {
  PackageFinish._(this.model, this.shader, this.atlas) {
    paint.shader = shader;
  }
  final PackageModel model;
  final FragmentShader shader;
  final Image atlas;
  final paint = Paint();
  Rect bounds = Rect.zero;
  double pixelRatio = 1;
  double light = .63;

  static Future<PackageFinish> load() async {
    final model = PackageModel.decode(
      await rootBundle.load('assets/prototype/ryzen.glb'),
    );
    final program = await FragmentProgram.fromAsset(
      'assets/prototype/package.frag',
    );
    final shader = program.fragmentShader();
    Image? atlas;
    try {
      final constants = model.uniforms;
      for (int i = 0; i < constants.length; i++) {
        shader.setFloat(12 + i, constants[i]);
      }
      atlas = buildMaterials(model);
      shader
        ..setImageSampler(0, atlas)
        ..setFloat(56, 1);
      return PackageFinish._(model, shader, atlas);
    } catch (_) {
      shader.dispose();
      atlas?.dispose();
      rethrow;
    }
  }

  void dispose() {
    paint.shader = null;
    shader.dispose();
    atlas.dispose();
  }
}

/// The package is always the outermost level. Its lens and layer offsets
/// stay in the same coordinate space throughout delid and return flights.
class RefinedPackage extends PackageMesh {
  RefinedPackage(this.finish);
  final PackageFinish finish;
  @override
  double get contactAnchor => PackageModel.contactAnchor;
  OrbitCamera? _camera;
  final _footprint = Path();
  final _point = Float32List(2);
  final _contact = Paint()
    ..color = const Color(0x4223384b)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  void _projectShadow(Canvas canvas, OrbitCamera camera) {
    final x = -.125 * math.cos(finish.light);
    final z = -.125 * math.sin(finish.light);
    final half = finish.model.parts['Board']!.radius.x;
    _footprint.reset();
    for (int i = 0; i < 4; i++) {
      camera.project(
        x + (i == 0 || i == 3 ? -half : half),
        boardLift - .35,
        z + (i < 2 ? -half : half),
        _point,
        0,
      );
      if (i == 0) {
        _footprint.moveTo(_point.first, _point.last);
      } else {
        _footprint.lineTo(_point.first, _point.last);
      }
    }
    _footprint.close();
    canvas.drawPath(_footprint, _contact);
  }

  @override
  late final double dieScale =
      finish.model.parts[dies.first.name]!.radius.x * 2 / dies.first.width;

  @override
  void draw(Canvas canvas, OrbitCamera camera) {
    if (camera.focal <= 0) return;
    _camera = camera;
    if (camera.pitch >= .1) _projectShadow(canvas, camera);
    final pixel = 1 / math.max(1.0, finish.pixelRatio);
    finish.shader
      ..setFloat(0, camera.centerX)
      ..setFloat(1, camera.centerY)
      ..setFloat(2, camera.focal)
      ..setFloat(3, OrbitCamera.distance)
      ..setFloat(4, math.cos(camera.yaw))
      ..setFloat(5, math.sin(camera.yaw))
      ..setFloat(6, math.cos(camera.pitch))
      ..setFloat(7, math.sin(camera.pitch))
      ..setFloat(8, lidLift)
      ..setFloat(9, boardLift)
      ..setFloat(10, dieLift)
      ..setFloat(11, finish.light)
      ..setFloat(39, .42 * pixel * OrbitCamera.distance / camera.focal)
      ..setFloat(57, pixel);
    canvas.drawRect(finish.bounds, finish.paint);
  }

  @override
  String? pick(double x, double y) {
    final camera = _camera;
    if (camera == null || camera.focal <= 0) return null;
    final name = finish.model.hit(
      camera,
      (x - camera.centerX) / camera.focal,
      (y - camera.centerY) / camera.focal,
      lidLift,
      boardLift,
      dieLift,
      refined: true,
    );
    if (name == 'Capacitor') return packageParts[1].name;
    if (name == 'AM5 contact field') return packageParts.last.name;
    return name;
  }
}
