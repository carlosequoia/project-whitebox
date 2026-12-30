import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/meshes.dart';

final _alu = coreParts.firstWhere((part) => part.unitLabel == 'ALU');

Future<Uint8List> _pixels(
  SiliconMesh mesh,
  OrbitCamera camera, {
  int density = 1,
}) async {
  final recorder = PictureRecorder();
  mesh.draw(Canvas(recorder)..scale(density.toDouble()), camera);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(280 * density, 310 * density);
    try {
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      return Uint8List.sublistView(bytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

void _checkPick(SiliconMesh mesh, OrbitCamera camera) {
  final point = Float32List(2);
  camera.project(SiliconMesh.unitX(_alu, 2), mesh.surface, _alu.z, point, 0);
  expect(mesh.pick(point[0], point[1]), _alu.name);
  expect(mesh.unitAt(_alu, Offset(point[0], point[1])), 2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'solid pictures are reused, invalidated on motion and released on exit',
    () {
      final camera = OrbitCamera()..prepare(280, 310, 0);
      final chip = SiliconMesh(Level.core, true);
      final created = Picture.onCreate;
      final pictures = <Picture>[];
      Picture.onCreate = (picture) {
        pictures.add(picture);
        created?.call(picture);
      };
      List<Picture> draw() {
        final recorder = PictureRecorder();
        chip.draw(Canvas(recorder), camera);
        recorder.endRecording().dispose();
        return pictures.where((p) => !p.debugDisposed).toList();
      }

      try {
        expect(draw(), isEmpty);
        final settled = draw();
        expect(settled, hasLength(2));
        chip.signalTime = .9;
        expect(draw(), orderedEquals(settled));
        camera
          ..pitch += .01
          ..prepare(280, 310, 0);
        expect(draw(), isEmpty);
        expect(draw(), hasLength(2));
        chip.spread = .2;
        expect(draw(), isEmpty);
        expect(draw(), hasLength(2));
      } finally {
        Picture.onCreate = created;
        chip.dispose();
      }
      expect(pictures.every((p) => p.debugDisposed), isTrue);
    },
  );

  test('stationary faces preserve every pixel and keep signals, light and selection live', () async {
    final camera = OrbitCamera()..prepare(280, 310, 0);
    final chip = SiliconMesh(Level.core, true)..coated = true;
    addTearDown(chip.dispose);
    final direct = await _pixels(chip, camera);
    expect(listEquals(direct, await _pixels(chip, camera)), isTrue);
    expect(listEquals(direct, await _pixels(chip, camera)), isTrue);
    _checkPick(chip, camera);

    chip.signalTime = .38;
    final pulses = await _pixels(chip, camera);
    expect(listEquals(pulses, direct), isFalse);
    chip.lightOffset = 1.4;
    final relit = await _pixels(chip, camera);
    expect(listEquals(relit, pulses), isFalse);
    chip.focus(_alu, 2);
    final focused = await _pixels(chip, camera);
    expect(listEquals(focused, relit), isFalse);
    _checkPick(chip, camera);

    final fresh = SiliconMesh(Level.core, true)
      ..coated = true
      ..signalTime = .38
      ..lightOffset = 1.4
      ..focus(_alu, 2);
    addTearDown(fresh.dispose);
    expect(
      listEquals(
        await _pixels(chip, camera, density: 2),
        await _pixels(fresh, camera, density: 2),
      ),
      isTrue,
    );
  });

  test('motion, spread, underside, resize and fitted navigation match direct drawing', () async {
    final camera = OrbitCamera()..prepare(280, 310, 0);
    final parent = OrbitCamera()
      ..yaw = .31
      ..prepare(280, 310, 0);
    final chip = SiliconMesh(Level.core, true, patterned: false);
    addTearDown(chip.dispose);

    Future<void> check(
      String pose, {
      double spread = 0,
      bool pick = true,
    }) async {
      chip.spread = spread;
      final fresh = SiliconMesh(Level.core, true, patterned: false)
        ..spread = spread
        ..elevation = chip.elevation;
      try {
        final expected = await _pixels(fresh, camera);
        for (var i = 0; i < 3; i++) {
          expect(
            listEquals(expected, await _pixels(chip, camera)),
            isTrue,
            reason: '$pose frame $i',
          );
          if (pick) _checkPick(chip, camera);
        }
      } finally {
        fresh.dispose();
      }
    }

    await check('stationary');
    for (final progress in [.2, .6, 1.0]) {
      // Same nominal angles, focal length and center as the stationary camera.
      camera
        ..prepare(280, 310, 0)
        ..frameFrom(parent, .41, .12, -.3, .42, .24, progress);
      await check('enter $progress');
    }
    camera
      ..yaw += .2
      ..prepare(280, 310, 0);
    await check('orbit');
    camera
      ..zoom = 1.27
      ..prepare(280, 310, 0);
    await check('zoom');
    camera
      ..panX = 22
      ..prepare(280, 310, 0);
    await check('pan');
    camera.prepare(240, 270, 0);
    await check('resize');
    chip.elevation = .3;
    await check('raised');
    await check('layers', spread: .6);
    camera
      ..pitch = -.72
      ..prepare(240, 270, 0);
    await check('underside', spread: .6, pick: false);
    chip.elevation = 0;
    camera
      ..reset()
      ..prepare(280, 310, 0);
    await check('restored');
  });
}
