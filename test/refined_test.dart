import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/meshes.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/prototype/package_model.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:game1_betabuild/explorer/refined_package.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart' show SizedBox, Slider;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'refined underside distinguishes pads, gaps, center and board edges',
    () async {
      final finish = await PackageFinish.load();
      addTearDown(finish.dispose);
      final chip = RefinedPackage(finish);
      addTearDown(chip.dispose);
      final camera = OrbitCamera();
      final p = Float32List(2);
      String? pick(double x, double z) {
        camera.project(x, -.24 + chip.boardLift, z, p, 0);
        return chip.pick(p[0], p[1]);
      }

      for (final (pitch, yaw, spread) in [
        (-1.4, .7, 0.0),
        (-.5, -.4, .58),
        (-1.1, 1.5, 1.0),
      ]) {
        chip.spread = spread;
        camera
          ..pitch = pitch
          ..yaw = yaw
          ..prepare(360, 400, 0);
        final recorder = PictureRecorder();
        chip.draw(Canvas(recorder), camera);
        recorder.endRecording().dispose();
        expect(pick(0, 0), 'Substrate');
        expect(pick(1.5, 1.5), 'AM5 contacts');
        expect(pick(1.55, 1.5), 'Substrate');
        expect(pick(2.2, 0), 'Substrate');
        expect(pick(-2.1, 0), 'AM5 contacts');
        expect(pick(-.5, .4), 'Substrate');
        expect(pick(-.6, .4), 'AM5 contacts');
        expect(pick(.5, -.5), 'AM5 contacts');
        expect(pick(.53, -.53), 'Substrate');
      }
    },
  );

  testWidgets(
    'default explorer keeps the compact toolbar and trace viewport stable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      expect(find.byTooltip('Studio lighting'), findsOneWidget);
      expect(tester.getSize(find.text('SMT')).height, greaterThan(12));
      await tester.tap(find.text('Trace'));
      await tester.pump();
      final view = find.byType(GameWidget<ExplorerScene>);
      final before = tester.getSize(view);
      await tester.tap(find.byTooltip('Next step'));
      await tester.pump();
      await tester.tap(find.byTooltip('Next step'));
      await tester.pump();
      expect(tester.getSize(view), before);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const MyApp(refined: false));
      expect(find.byTooltip('Studio lighting'), findsNothing);
      expect(find.text('Trace'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'Canvas and shader keep identical transforms while opening and closing',
    () async {
      final finish = await PackageFinish.load();
      addTearDown(finish.dispose);
      final shader = RefinedPackage(finish);
      final canvas = packageMesh();
      addTearDown(canvas.dispose);
      for (final amount in [0.0, .08, .12, .61, 1.0, .75, .03, 0.0]) {
        shader.spread = canvas.spread = amount;
        expect(shader.lidLift, canvas.lidLift);
        expect(shader.boardLift, canvas.boardLift);
        expect(shader.dieLift, canvas.dieLift);
      }
    },
  );
  test(
    'parallel rays and moving layers pick the nearest package surface',
    () async {
      final model = PackageModel.decode(
        await rootBundle.load('assets/prototype/ryzen.glb'),
      );
      final camera = OrbitCamera()
        ..yaw = 0
        ..pitch = 0;
      expect(model.hit(camera, 0, -.02, 0, 0, 0), 'Heat spreader');
      expect(model.hit(camera, 0, .008, 0, 0, 0), 'Substrate');
      expect(model.hit(camera, .4, 0, 0, 0, 0), isNull);
      for (int i = 1; i <= 10; i++) {
        final t = i / 10;
        expect(
          model.hit(camera, 0, -(2.2 * t + .23) / 15, 2.2 * t, -2.45 * t, 0),
          'Heat spreader',
        );
        expect(
          model.hit(camera, 0, (2.45 * t + .12) / 15, 2.2 * t, -2.45 * t, 0),
          'Substrate',
        );
      }
    },
  );
  test('lighting eases along the short arc independently of frame rate', () {
    double aim(int steps) {
      final game = ExplorerScene(refined: true)
        ..onGameResize(Vector2(390, 505));
      addTearDown(game.onDispose);
      game.aimLight(3.1);
      game.update(1);
      game.aimLight(-3.1);
      for (int i = 0; i < steps; i++) {
        game.update(.08 / steps);
      }
      expect(game.spinning, isFalse);
      expect(game.lightAngle.abs(), greaterThan(3));
      return game.lightAngle;
    }

    expect(aim(8), closeTo(aim(1), .00001));
  });

  testWidgets(
    'studio lighting fits the compact header and closes after resize',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp(refined: true));
      await tester.tap(find.byTooltip('Studio lighting'));
      await tester.pump();
      expect(find.byType(Slider), findsOneWidget);
      await tester.drag(find.byType(Slider), const Offset(-50, 0));
      await tester.binding.setSurfaceSize(const Size(1, 1));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(360, 640));
      await tester.pump();
      await tester.tap(find.byTooltip('Reset light'));
      await tester.tap(find.byTooltip('Close lighting'));
      await tester.pump();
      expect(find.byTooltip('Studio lighting'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'refined package picks all three dies and restores layers and zoom',
    () async {
      final game = ExplorerScene(refined: true)
        ..onGameResize(Vector2(390, 505));
      addTearDown(game.onDispose);
      await game.onLoad();
      void draw(double elapsed) {
        game.update(elapsed);
        final recorder = PictureRecorder();
        game.render(Canvas(recorder));
        recorder.endRecording().dispose();
      }

      draw(0);
      expect(game.mesh, isA<RefinedPackage>());
      final finish = (game.mesh as RefinedPackage).finish;
      expect(game.mesh.pick(195, 252), packageParts.first.name);
      game.toggleLayers();
      draw(.8);
      game.move(0, 0, 1.12, true);
      final zoom = game.orbit.zoom;
      final p = Float32List(2);
      for (final die in dies) {
        draw(0);
        final chip = finish.model.parts[die.name]!;
        game.orbit.project(chip.center.x, chip.top, chip.center.z, p, 0);
        expect(game.mesh.pick(p[0], p[1]), die.name);
        game.tap(Offset(p[0], p[1]));
        draw(.6);
        expect(game.selected, die);
        game.back();
        draw(.6);
        game.back();
        draw(.415);
        draw(.08);
        expect((game.mesh as RefinedPackage).finish, same(finish));
        expect(game.expanded, isTrue);
        expect(game.orbit.zoom, closeTo(zoom, .00001));
      }
      game.reset();
      game.orbit.pitch = -1.45;
      draw(0);
      // The blank center of the refined underside is exposed substrate.
      expect(game.mesh.pick(195, 252), packageParts[1].name);
      game.orbit.project(1.5, -.24, 1.5, p, 0);
      expect(game.mesh.pick(p[0], p[1]), packageParts.last.name);
      game.tap(Offset(p[0], p[1]));
      draw(.6);
      expect(game.selected, packageParts.last);
      final rails = [const Offset(195, 17), const Offset(195, 484)];
      expect(rails.map(game.labels.pick), contains(packageParts.last));
    },
  );
}
