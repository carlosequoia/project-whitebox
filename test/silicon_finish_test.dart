import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/meshes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'coating affects the silicon surface while keeping the same pick and pose',
    () async {
      final scene = ExplorerScene(refined: true)
        ..onGameResize(Vector2(300, 350));
      addTearDown(scene.onDispose);
      scene.select(packageParts.first);
      scene.enter();
      scene.update(1);
      final chip = scene.mesh as SiliconMesh;
      expect(chip.coated, isTrue);
      final xy = Float32List(2);
      Future<Uint8List> render() async {
        final recorder = PictureRecorder();
        scene.render(Canvas(recorder));
        final picture = recorder.endRecording();
        final image = await picture.toImage(300, 350);
        final pixels = await image.toByteData(format: ImageByteFormat.rawRgba);
        image.dispose();
        picture.dispose();
        scene.orbit.project(dies.first.x, chip.surface, dies.first.z, xy, 0);
        expect(chip.pick(xy[0], xy[1]), dies.first.name);
        return pixels!.buffer.asUint8List();
      }

      final coated = await render();
      chip.coated = false;
      final plain = await render();
      int changed = 0;
      for (int i = 0; i < plain.length; i += 4) {
        if ((plain[i] - coated[i]).abs() > 1) changed++;
        expect(plain[i + 3], coated[i + 3]);
      }
      expect(changed, greaterThan(100));
      expect(changed, lessThan(300 * 350 ~/ 2));
    },
  );
}
