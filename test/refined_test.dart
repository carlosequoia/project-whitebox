import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/refined_package.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart' show SizedBox, Slider;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
      expect(game.mesh.pick(195, 252), packageParts.last.name);
    },
  );
}
