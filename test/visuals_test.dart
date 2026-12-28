import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/heat_trace.dart';
import 'package:game1_betabuild/explorer/meshes.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('heat builds, cools and reproduces exactly after a seek', () {
    final run = WorkloadRun.preset(CpuPreset.gaming);
    final trace = HeatTrace(run);
    final clock = WorkloadClock(run);
    expect(trace.at(0, 0), greaterThan(trace.at(0, 11)));
    expect(trace.at(0, 11), 0);
    final lastBusy = run.frames.lastIndexWhere(
      (f) => f.cores[1].activity == Activity.active,
    );
    expect(lastBusy, lessThan(clock.last));
    expect(trace.at(clock.last, 1), lessThan(trace.at(lastBusy, 1)));
    clock.seek(4);
    final heat = trace.sample(clock, 0);
    clock.toggle();
    clock.advance(.25);
    expect(trace.sample(clock, 0), closeTo((heat + trace.at(5, 0)) * .5, 1e-6));
    clock.advance(200);
    clock.seek(4);
    expect(trace.sample(clock, 0), heat);
  });

  test('fabric and controller warm only on modeled traffic', () {
    final hit = WorkloadRun.sandbox([Instruction.l3]);
    expect(HeatTrace(hit).at(2, HeatTrace.fabric), 0);
    final miss = HeatTrace(WorkloadRun.sandbox([Instruction.ram]));
    expect(miss.at(2, HeatTrace.l3), greaterThan(0));
    expect(miss.at(2, HeatTrace.l3 + 1), 0);
    expect(miss.at(2, HeatTrace.fabric), 0);
    expect(miss.at(3, HeatTrace.fabric), greaterThan(0));
    expect(miss.at(3, HeatTrace.controller), 0);
    expect(miss.at(4, HeatTrace.controller), greaterThan(0));
  });

  void draw(ExplorerScene scene, double dt) {
    scene.update(dt);
    final recorder = ui.PictureRecorder();
    scene.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
  }

  test('signal highlights move only on visible patterned faces', () async {
    final camera = OrbitCamera()..yaw = 0;
    Future<Uint8List> pixels(
      SiliconMesh mesh,
      double seconds,
      double pitch,
    ) async {
      camera
        ..pitch = pitch
        ..prepare(360, 360, 0);
      mesh.signalTime = seconds;
      final recorder = ui.PictureRecorder();
      mesh.draw(ui.Canvas(recorder), camera);
      final picture = recorder.endRecording();
      final image = await picture.toImage(360, 360);
      picture.dispose();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }

    final io = SiliconMesh(Level.io, true);
    addTearDown(io.dispose);
    final first = await pixels(io, .1, 1.3);
    expect(await pixels(io, .7, 1.3), isNot(orderedEquals(first)));
    expect(await pixels(io, .1, 1.3), orderedEquals(first));
    final underside = await pixels(io, .1, -1.3);
    expect(await pixels(io, .7, -1.3), orderedEquals(underside));
    final workloads = SiliconMesh(Level.dies, true, patterned: false);
    final plain = await pixels(workloads, .1, 1.3);
    expect(await pixels(workloads, .7, 1.3), orderedEquals(plain));
  });

  testWidgets(
    'touch freezes signals and focus easing is independent of frame rate',
    (tester) async {
      ExplorerScene start() {
        final scene = ExplorerScene()..onGameResize(Vector2(390, 480));
        addTearDown(scene.onDispose);
        scene.select(packageParts.first);
        scene.enter();
        draw(scene, .6);
        scene.select(dies.first);
        return scene;
      }

      final one = start(), many = start();
      one.touches++;
      final time = one.mesh.signalTime;
      draw(one, .2);
      expect(one.mesh.signalTime, time);
      one.touches--;
      draw(one, .23);
      for (int i = 0; i < 23; i++) {
        many.update(.01);
      }
      expect(one.mesh.signalTime, closeTo(time + .23, 1e-9));
      expect(one.orbit.zoom, closeTo((1.13 + 1.48) / 2, 1e-9));
      expect(many.orbit.zoom, closeTo(one.orbit.zoom, 1e-9));
      expect(many.orbit.panX, closeTo(one.orbit.panX, 1e-9));
      draw(one, .24);
      one.move(0, 0, 1.5, true);
      draw(one, 0);
      final p = Float32List(2);
      one.orbit.project(dies.first.x, one.mesh.surface, dies.first.z, p, 0);
      expect(p[0], closeTo(195, 1));
      expect(p[1], closeTo(240, 7));
    },
  );

  testWidgets(
    'a zoomed label stays on its rail and preserves the selected unit',
    (tester) async {
      final scene = ExplorerScene()..onGameResize(Vector2(390, 480));
      addTearDown(scene.onDispose);
      for (final part in [packageParts.first, dies.first, ccdParts.first]) {
        scene.select(part);
        scene.enter();
        draw(scene, .6);
      }
      final group = coreParts.firstWhere((p) => p.repeat == 6);
      scene.select(group, index: 2);
      draw(scene, .6);
      const top = ui.Offset(195, 17), bottom = ui.Offset(195, 459);
      final point = scene.labels.pick(top) == group ? top : bottom;
      expect(scene.labels.pick(point), group);
      draw(scene, 2);
      expect(scene.labels.pick(point), group);
      scene.tap(point);
      expect(scene.unit, 2);
      expect(scene.focusTitle, 'ALU 3 of 6');
    },
  );

  testWidgets(
    'level flights expand, reverse and yield to manual camera input',
    (tester) async {
      final scene = ExplorerScene()..onGameResize(Vector2(390, 480));
      addTearDown(scene.onDispose);
      scene.select(packageParts.first);
      draw(scene, .5);
      scene.enter();
      expect(scene.inFlight, isTrue);
      draw(scene, .15);
      final p = Float32List(4);
      double width() {
        scene.orbit.project(-1, 0, 0, p, 0);
        scene.orbit.project(1, 0, 0, p, 2);
        return p[2] - p[0];
      }

      final small = width();
      draw(scene, .4);
      expect(width(), greaterThan(small));
      expect(scene.inFlight, isFalse);
      scene.select(dies[1]);
      scene.enter();
      draw(scene, .2);
      scene.move(8, 0, 1, false);
      expect(scene.inFlight, isFalse);
      scene.back();
      expect(scene.inFlight, isTrue);
      draw(scene, .24);
      draw(scene, .3);
      expect(scene.level, Level.dies);
      expect(scene.inFlight, isFalse);
    },
  );

  testWidgets('pick individual ALUs and AGUs after lifting the routing layer', (
    tester,
  ) async {
    final scene = ExplorerScene()..onGameResize(Vector2(390, 480));
    addTearDown(scene.onDispose);
    for (final part in [packageParts.first, dies.first, ccdParts.first]) {
      scene.select(part);
      scene.enter();
      draw(scene, .6);
    }
    expect(scene.level, Level.core);
    final p = Float32List(2);
    for (final part in coreParts.where((part) => part.repeat > 1)) {
      for (int i = 0; i < part.repeat; i++) {
        scene.toggleLayers();
        draw(scene, .7);
        final mesh = scene.mesh;
        expect(mesh.surface, greaterThan(1));
        final x = SiliconMesh.unitX(part, i);
        scene.orbit.project(x, mesh.surface, part.z, p, 0);
        expect(mesh.pick(p[0], p[1]), part.name);
        scene.tap(ui.Offset(p[0], p[1]));
        expect(scene.unit, i);
        expect(scene.selected, part);
        draw(scene, .75);
        expect(scene.expanded, isFalse);
        expect(mesh.surface, closeTo(.194, .001));
        scene.orbit.project(x, mesh.surface, part.z, p, 0);
        expect(p[0], closeTo(195, 1));
        expect(p[1], closeTo(240, 7));
      }
    }
  });

  testWidgets(
    'compact breadcrumbs open earlier levels without clipping names',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      final view = find.byType(GameWidget<ExplorerScene>);
      final game = tester
          .state<GameWidgetState<ExplorerScene>>(view)
          .currentGame;
      for (final part in [packageParts.first, dies.first, ccdParts.first]) {
        game.select(part);
        game.enter();
        await tester.pump(const Duration(milliseconds: 600));
      }
      expect(find.byTooltip('Earlier levels'), findsOneWidget);
      await tester.tap(find.byTooltip('Earlier levels'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.text('Package'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(game.level, Level.package);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'all four board corners land on each tilted part at its actual size',
    () {
      final parent = OrbitCamera()
        ..zoom = 1.24
        ..panX = 37
        ..panY = -25
        ..yaw = .49
        ..pitch = .84
        ..prepare(640, 560, 3);
      final child = OrbitCamera()..yaw = -1.3;
      final points = Float32List(4);
      for (final part in [...dies, ccdParts.first, packageParts.first]) {
        child.prepare(640, 560, 3);
        child.frameFrom(
          parent,
          part.x,
          .194,
          part.z,
          part.width / SiliconMesh.boardSize,
          part.depth / SiliconMesh.boardSize,
          0,
        );
        for (final u in [-.5, .5]) {
          for (final v in [-.5, .5]) {
            parent.project(
              part.x + u * part.width,
              .194,
              part.z + v * part.depth,
              points,
              0,
            );
            child.project(
              u * SiliconMesh.boardSize,
              .194,
              v * SiliconMesh.boardSize,
              points,
              2,
            );
            expect(points[2], closeTo(points[0], .001), reason: part.name);
            expect(points[3], closeTo(points[1], .001), reason: part.name);
          }
        }
        // The routing plane must use the same transform as the solid faces.
        final rec = ui.PictureRecorder();
        child.onPlane(ui.Canvas(rec), .194);
        child.planePoint(points[0], points[1], points);
        expect(points[0], closeTo(SiliconMesh.boardSize / 2, .001));
        expect(points[1], closeTo(SiliconMesh.boardSize / 2, .001));
        rec.endRecording().dispose();
      }
    },
  );

  testWidgets(
    'Back and Delidded restore the original view and never shrink past a die',
    (tester) async {
      final scene = ExplorerScene()..onGameResize(Vector2(640, 560));
      addTearDown(scene.onDispose);
      scene.select(packageParts.first);
      scene.enter();
      draw(scene, .6);
      scene.move(25, 12, 1, false);
      scene.move(-26, 15, 1.18, true);
      final pose = (
        scene.orbit.zoom,
        scene.orbit.yaw,
        scene.orbit.pitch,
        scene.orbit.panX,
        scene.orbit.panY,
      );
      for (final part in dies) {
        scene.select(part);
        draw(scene, .5);
        scene.enter();
        draw(scene, .6);
        final outgoing = scene.mesh;
        if (part == dies.first) {
          scene.back();
        } else {
          scene.goTo(1);
        }
        final p = Float32List(2);
        // Check both sides of each boundary throughout the fade. The
        // departing mesh must neither overshoot nor collapse to a point.
        for (final dt in [.415, .045]) {
          draw(scene, dt);
          for (final side in [-1.0, 1.0]) {
            for (final edge in [.499, .501]) {
              scene.orbit.project(
                part.x + part.width * side * edge,
                .194,
                part.z,
                p,
                0,
              );
              expect(
                outgoing.pick(p[0], p[1]) != null,
                edge < .5,
                reason: part.name,
              );
              scene.orbit.project(
                part.x,
                .194,
                part.z + part.depth * side * edge,
                p,
                0,
              );
              expect(
                outgoing.pick(p[0], p[1]) != null,
                edge < .5,
                reason: part.name,
              );
            }
          }
        }
        draw(scene, .05);
        expect(scene.inFlight, isFalse);
        expect(scene.level, Level.dies);
        expect((
          scene.orbit.zoom,
          scene.orbit.yaw,
          scene.orbit.pitch,
          scene.orbit.panX,
          scene.orbit.panY,
        ), pose);
        expect(scene.selected, isNull);
      }
    },
  );

  testWidgets(
    'returning through nested levels restores lifted layers and the pre-focus pose',
    (tester) async {
      final scene = ExplorerScene()..onGameResize(Vector2(390, 480));
      addTearDown(scene.onDispose);
      scene.toggleLayers();
      draw(scene, .8);
      scene.select(dies.first);
      draw(scene, .6);
      scene.enter();
      draw(scene, .6);
      scene.toggleLayers();
      draw(scene, .7);
      final lifted = scene.mesh.surface;
      scene.select(ccdParts.first);
      draw(scene, .8);
      scene.enter();
      draw(scene, .6);
      scene.back();
      draw(scene, .6);
      expect(scene.expanded, isTrue);
      expect(scene.mesh.surface, lifted);
      scene.back();
      draw(scene, .6);
      scene.back();
      draw(scene, .6);
      expect(scene.expanded, isTrue);
      expect((scene.mesh as PackageMesh).lidLift, greaterThan(2));
      scene.reset();
      scene.move(0, 0, 1.3, true);
      scene.select(packageParts.first);
      draw(scene, .6);
      scene.back();
      expect(scene.orbit.zoom, closeTo(1.16, .001));
      draw(scene, .6);
      expect(scene.orbit.zoom, closeTo(1.3, .001));
    },
  );
}
