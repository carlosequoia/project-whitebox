import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
