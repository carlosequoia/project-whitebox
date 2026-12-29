import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/refined_package.dart';
import 'package:game1_betabuild/explorer/scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
