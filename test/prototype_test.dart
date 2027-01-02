import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/prototype/comparison_game.dart';
import 'package:game1_betabuild/explorer/prototype/package_model.dart';
import 'package:game1_betabuild/overlays/comparison_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GLB instance bounds match the package, contacts and CCDs', () async {
    final data = await rootBundle.load('assets/prototype/ryzen.glb');
    final model = PackageModel.decode(data);
    expect(model.parts.length, 41);
    expect(model.uniforms, hasLength(44));
    expect(model.uniforms.take(4), [1.55, .28, closeTo(1.38, .001), 2.04]);
    expect(model.parts.values.where((p) => p.material == 3), hasLength(24));
    final camera = OrbitCamera()
      ..yaw = 0
      ..pitch = 1.5;
    expect(model.hit(camera, 0, 0, 0, 0, 0), packageParts.first.name);
    camera.pitch = -1.5;
    expect(model.hit(camera, 0, 0, 0, 0, 0), 'AM5 contact field');
    camera
      ..pitch = .37
      ..prepare(400, 500, 0);
    final p = Float32List(2);
    for (final part in dies) {
      final chip = model.parts[part.name]!;
      final lid = model.parts['Lid']!;
      expect(chip.center.x.abs() + chip.radius.x, lessThan(lid.radius.x));
      expect(chip.center.z.abs() + chip.radius.z, lessThan(lid.radius.z));
      expect(chip.top, lessThan(lid.center.y - lid.radius.y));
      camera.project(chip.center.x, chip.top, chip.center.z, p, 0);
      expect(
        model.hit(
          camera,
          (p[0] - 200) / 792,
          (p[1] - 250) / 792,
          2.2,
          -2.45,
          0,
        ),
        part.name,
      );
    }
    expect(() => PackageModel.decode(ByteData(32)), throwsFormatException);
    expect(
      () => PackageModel.decode(ByteData.sublistView(data, 0, 44)),
      throwsFormatException,
    );
  });

  test(
    'package shader responds to light and preserves the comparison pose',
    () async {
      final game = ComparisonGame()..onGameResize(Vector2(240, 280));
      addTearDown(game.onDispose);
      await game.onLoad();
      expect(game.error, isNull);
      Future<Uint8List> pixels() async {
        final rec = ui.PictureRecorder();
        game.render(ui.Canvas(rec));
        final picture = rec.endRecording();
        final image = await picture.toImage(240, 280);
        picture.dispose();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      }

      final frame = await pixels();
      expect(frame[4 * (140 * 240 + 120) + 3], 255);
      expect(game.refined, isTrue);
      game.tap(const ui.Offset(120, 140));
      expect(game.selection, packageParts.first.name);
      game.compare(true);
      final original = await pixels();
      expect(original, isNot(orderedEquals(frame)));
      game.compare(true, refine: true);
      expect(game.selection, packageParts.first.name);
      expect(await pixels(), orderedEquals(frame));
      game.pixelRatio = 2;
      expect(await pixels(), isNot(orderedEquals(frame)));
      game.compare(true);
      expect(await pixels(), orderedEquals(original));
      game.pixelRatio = 1;
      game.compare(true, refine: true);
      game.light += 1.8;
      expect(await pixels(), isNot(orderedEquals(frame)));
      game.show(PackagePose.layers);
      game.update(.75);
      final pose = (game.orbit.pitch, game.orbit.yaw, game.orbit.zoom);
      game.compare(false);
      await pixels();
      expect((game.orbit.pitch, game.orbit.yaw, game.orbit.zoom), pose);
      game.compare(true);
      game.show(PackagePose.underside);
      game.update(.75);
      expect(game.orbit.pitch, lessThan(0));
      final oldContacts = await pixels();
      game.tap(const ui.Offset(120, 140));
      expect(game.selection, 'AM5 contact field');
      // Canvas prepares the same camera, including the idle vertical offset.
      // Locate a real land before switching back to the refined shader.
      game.compare(false);
      await pixels();
      final land = Float32List(2);
      game.orbit.project(1.5, -.24, 1.5, land, 0);
      game.compare(true, refine: true);
      expect(await pixels(), isNot(orderedEquals(oldContacts)));
      game.tap(const ui.Offset(120, 140));
      expect(game.selection, 'Substrate');
      game.tap(ui.Offset(land[0], land[1]));
      expect(game.selection, 'AM5 contact field');
      game.reset();
      for (int i = 0; i < 60; i++) {
        game.update(1 / 60);
      }
      expect(game.interval, closeTo(1000 / 60, .01));
    },
  );

  testWidgets(
    'render lab fits compact screens and keeps both comparisons available',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: ComparisonScreen()));
      await tester.pump();
      expect(find.text('Refined'), findsOneWidget);
      await tester.tap(find.text('9 · Canvas'));
      await tester.pump();
      await tester.tap(find.text('Layers'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.binding.setSurfaceSize(const Size(1, 1));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(390, 820));
      await tester.pump();
      expect(find.text('9.5 · Shader'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
