import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:game1_betabuild/explorer/meshes.dart';
import 'package:game1_betabuild/explorer/flow.dart';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';

import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('project the origin to the center and enlarge nearer geometry', () {
    final camera = OrbitCamera()
      ..yaw = 0
      ..pitch = 0
      ..prepare(400, 600, 0);
    final points = Float32List(6);
    camera.project(0, 0, 0, points, 0);
    camera.project(1, 1, -2, points, 2);
    camera.project(1, 1, 2, points, 4);
    expect(points[0], 200);
    expect(points[1], 300);
    expect(points[4], greaterThan(points[2]));
    expect(points[5], lessThan(points[3]));
  });

  testWidgets('pick the lid and navigate both die branches', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final view = find.byType(GameWidget<ExplorerScene>);
    final game = tester.state<GameWidgetState<ExplorerScene>>(view).currentGame;
    await tester.tap(view);
    await tester.pump();
    expect(game.selected, packageParts.first);
    await tester.tap(find.text('Delid'));
    await tester.pump();
    expect(game.level, Level.dies);
    game.select(dies.first);
    game.enter();
    expect(game.level, Level.ccd);
    expect(game.parts.where((p) => p.inside == Level.core), hasLength(6));
    game.select(ccdParts.first);
    game.enter();
    expect(game.level, Level.core);
    game.back();
    expect(game.level, Level.ccd);
    game.goTo(1);
    game.select(dies.last);
    game.enter();
    await tester.pump();
    expect(game.level, Level.io);
    expect(game.parts, hasLength(4));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('separate the layers, pick a die and reassemble the package', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    final view = find.byType(GameWidget<ExplorerScene>);
    final scene = tester
        .state<GameWidgetState<ExplorerScene>>(view)
        .currentGame;
    await tester.tap(find.text('Layers'));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 75));
    }
    expect(find.text('Assemble'), findsOneWidget);
    final mesh = scene.mesh as PackageMesh;
    expect(mesh.lidLift, greaterThan(mesh.dieLift));
    expect(mesh.boardLift, lessThan(mesh.dieLift));
    final xy = Float32List(2);
    for (final die in dies) {
      scene.orbit.project(die.x, .196, die.z, xy, 0);
      expect(mesh.pick(xy[0], xy[1]), die.name);
    }
    await tester.tapAt(tester.getTopLeft(view) + Offset(xy[0], xy[1]));
    await tester.pump();
    expect(scene.selected, dies.last);
    expect(scene.level, Level.dies);
    scene.goTo(0);
    await tester.pump();
    expect(scene.expanded, isFalse);
    expect((scene.mesh as PackageMesh).lidLift, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('specs sheet displays clock, cache and launch details', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('Specs'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Up to 5.6 GHz'), findsOneWidget);
    expect(find.text('960 KB'), findsOneWidget);
    expect(find.text('64 MB'), findsOneWidget);
    expect(find.text(r'$499'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('play, pause, step and change speed in the instruction path', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('How It Works'));
    await tester.pump();
    final game = tester
        .state<GameWidgetState<ExplorerScene>>(
          find.byType(GameWidget<ExplorerScene>),
        )
        .currentGame;
    expect(find.text('RAM'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final flow = game.flow!;
    expect(flow.progress, greaterThan(0));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    final start = flow.progress;
    await tester.pump(const Duration(milliseconds: 120));
    expect(flow.progress, start);
    await tester.tap(find.text('Step'));
    await tester.pump();
    expect(find.text('I/O die'), findsOneWidget);
    await tester.tap(find.text('1×'));
    await tester.pump();
    expect(flow.speed, 2);
    game.togglePlay();
    game.update(stages.length * FlowTrace.secondsPerStep);
    await tester.pump();
    expect(find.text('Write back'), findsOneWidget);
    expect(flow.playing, isFalse);
    await tester.tap(find.text('3D view'));
    await tester.pump();
    expect(game.flow, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('orbit, scroll zoom, pinch, pan and reset a phone viewport', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final view = find.byType(GameWidget<ExplorerScene>);
    final game = tester.state<GameWidgetState<ExplorerScene>>(view).currentGame;
    final center = tester.getCenter(view);
    final yaw = game.orbit.yaw;
    final finger = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.orbit.yaw, yaw);
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(35, 0));
    await finger.up();
    expect(game.orbit.yaw, greaterThan(yaw));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -90)),
    );
    final zoom = game.orbit.zoom;
    expect(zoom, greaterThan(1));
    final left = await tester.startGesture(
      center - const Offset(35, 0),
      pointer: 7,
    );
    final right = await tester.startGesture(
      center + const Offset(35, 0),
      pointer: 8,
    );
    for (int i = 0; i < 4; i++) {
      await left.moveBy(const Offset(-10, 10));
      await right.moveBy(const Offset(10, 10));
    }
    await left.up();
    await right.up();
    expect(game.orbit.zoom, greaterThan(zoom));
    expect(game.orbit.panY, greaterThan(0));
    await tester.tap(find.byTooltip('Reset View'));
    await tester.pump();
    expect(game.orbit.zoom, 1);
    expect(game.orbit.panY, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('engraved R stays continuous on a tilted phone-sized package', () async {
    final mesh = packageMesh();
    final camera = OrbitCamera()..prepare(390, 470, 0);
    final recorder = ui.PictureRecorder();
    mesh.draw(ui.Canvas(recorder), camera);
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(390, 470);
    addTearDown(image.dispose);
    final pixels = (await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!;
    final point = Float32List(2);
    // Sample the R stem on the lid. Allow a pixel for antialiasing.
    for (var i = 0; i <= 16; i++) {
      camera.project(-1.12, .47, -.51 + i * .023, point, 0);
      final x = point[0].floor(), y = point[1].floor();
      var darkest = 255;
      for (var u = x - 1; u <= x + 1; u++) {
        for (var v = y - 1; v <= y + 1; v++) {
          final red = pixels.getUint8((v * image.width + u) * 4);
          if (red < darkest) darkest = red;
        }
      }
      expect(darkest, lessThan(140), reason: 'Missing engraving at ($x, $y)');
    }
  });

  test('only the underside contact grid picks as gold pads', () {
    final mesh = packageMesh();
    final camera = OrbitCamera();
    final point = Float32List(2);
    String? pick(double x, double y, double z) {
      camera.project(x, y, z, point, 0);
      return mesh.pick(point[0], point[1]);
    }

    for (final angle in [-1.4, -.5, .5, 1.4]) {
      for (final yaw in [0.0, .7, 1.8, 3.6]) {
        camera
          ..yaw = yaw
          ..pitch = angle
          ..prepare(360, 400, 0);
        final recorder = ui.PictureRecorder();
        mesh.draw(ui.Canvas(recorder), camera);
        recorder.endRecording().dispose();
        if (angle < 0) {
          expect(pick(1.464, -.24, 1.464), packageParts.last.name);
          expect(pick(0, -.24, 0), packageParts[1].name);
          expect(pick(2.13, -.24, 0), packageParts[1].name);
        } else {
          expect(pick(0, .47, 0), packageParts.first.name);
          expect(pick(1.464, -.24, 1.464), isNot(packageParts.last.name));
        }
      }
    }
  });

  testWidgets('each guided stop keeps both ends of the path in view', (
    tester,
  ) async {
    final scene = ExplorerScene()
      ..onGameResize(Vector2(340, 320))
      ..showFlow(true);
    final point = Float32List(2);
    for (int i = 0; i < stages.length; i++) {
      scene.update(.6);
      final recorder = ui.PictureRecorder();
      scene.render(ui.Canvas(recorder));
      recorder.endRecording().dispose();
      expect(scene.flow!.step, i);
      for (final z in [-3.72, 3.8]) {
        scene.orbit.project(FlowTrace.x(i), 0, z, point, 0);
        expect(point[1], inInclusiveRange(0, 320));
      }
      scene.orbit.project(FlowTrace.x(i), .15, FlowTrace.z(i), point, 0);
      expect(scene.flow!.mesh.pick(point[0], point[1]), stages[i].$1);
      scene.nextStep();
    }
    scene.onDispose();
  });

  testWidgets('inspect and freeze phases, then follow the next stage', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('How It Works'));
    await tester.pump();
    await tester.tap(find.text('Details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Open the row'), findsOneWidget);
    await tester.tap(find.text('Select columns'));
    await tester.pump();
    expect(find.byTooltip('Play detail'), findsOneWidget);
    await tester.tap(find.text('Next stage'));
    await tester.pump();
    expect(find.text('Receive the burst'), findsOneWidget);
    expect(find.byTooltip('Pause detail'), findsOneWidget);
    await tester.tap(find.byTooltip('Close details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('I/O die'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'tilted board corners fit the viewport with the camera following RAM',
    () {
      final camera = OrbitCamera()
        ..zoom = .925
        ..yaw = -.24
        ..pitch = 1.10
        ..panY = 18
        ..panX = 32
        ..prepare(640, 558, 0);
      final xy = Float32List(2);
      camera.fitBoard(640, 558);
      for (final x in [-3.23, 3.23]) {
        for (final z in [-3.8, 3.8]) {
          camera.project(x, -.27, z, xy, 0);
          expect(xy[0], inInclusiveRange(0, 640));
          expect(xy[1], inInclusiveRange(0, 558));
        }
      }
    },
  );
}
