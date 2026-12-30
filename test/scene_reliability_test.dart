import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/instruction_game.dart';
import 'package:game1_betabuild/explorer/instruction_lab.dart';
import 'package:game1_betabuild/explorer/learning.dart';
import 'package:game1_betabuild/explorer/meshes.dart';
import 'package:game1_betabuild/explorer/refined_package.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/learning_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void draw(ExplorerScene scene, double elapsed) {
    scene.update(elapsed);
    final recorder = ui.PictureRecorder();
    scene.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
  }

  test('all ten units stay centered through collapse, resize and interrupted focus', () {
    final scene = ExplorerScene(refined: true)
      ..onGameResize(Vector2(320, 118))
      ..openSite(1, 4);
    addTearDown(scene.onDispose);
    draw(scene, .5);
    scene.move(20, -7, 1.1, true);
    final point = Float32List(2);
    for (final part in coreParts.where((p) => p.repeat > 1)) {
      for (int unit = 0; unit < part.repeat; unit++) {
        scene.select(part, index: unit);
        draw(scene, .17);
        scene.onGameResize(Vector2(1, 1));
        scene.onGameResize(Vector2.zero());
        scene.onGameResize(Vector2(390, 429));
        draw(scene, .35);
        scene.reducedMotion = true;
        for (final size in [
          Vector2(390, 429),
          Vector2(360, 336),
          Vector2(320, 118),
        ]) {
          scene.onGameResize(size);
          draw(scene, 0);
          scene.orbit.project(
            SiliconMesh.unitX(part, unit),
            scene.mesh.surface,
            part.z,
            point,
            0,
          );
          expect(point[0], closeTo(size.x / 2, .001));
          expect(point[1], closeTo(size.y / 2, .001));
          expect(scene.mesh.pick(size.x / 2, size.y / 2), part.name);
          expect(scene.unit, unit);
        }
        scene.reducedMotion = false;
      }
    }
    scene.back();
    draw(scene, 1);
    expect(scene.orbit.panX, closeTo(20, .001));
    expect(scene.orbit.panY, closeTo(-7, .001));
  });

  test(
    'inspection holds position while idle package motion remains available',
    () {
      final scene = ExplorerScene()..onGameResize(Vector2(360, 250));
      addTearDown(scene.onDispose);
      draw(scene, .75);
      expect(scene.orbit.centerY, isNot(125));
      scene.toggleLayers();
      draw(scene, 1);
      for (int i = 0; i < 10; i++) {
        draw(scene, .5);
        expect(scene.orbit.centerY, 125);
      }
      scene.reset();
      draw(scene, .5);
      expect(scene.orbit.centerY, isNot(125));
    },
  );

  test(
    'resize during entry and return preserves nested views and anchor size',
    () {
      final scene = ExplorerScene()..onGameResize(Vector2(320, 240));
      addTearDown(scene.onDispose);
      scene.move(30, -15, 1.22, true);
      for (int i = 0; i < 4; i++) {
        scene.select(packageParts.first);
        scene.enter();
        draw(scene, .23);
        scene.onGameResize(Vector2(360, 410));
        draw(scene, .4);
        scene.move(-21, 12, 1.1, true);
        scene.select(dies.first);
        scene.enter();
        draw(scene, .7);
        final outgoing = scene.mesh;
        scene.back();
        draw(scene, .15);
        scene.onGameResize(Vector2(480, 600));
        draw(scene, .275);
        final p = Float32List(2);
        for (final side in [-1.0, 1.0]) {
          for (final edge in [.499, .501]) {
            final die = dies.first;
            scene.orbit.project(
              die.x + die.width * edge * side,
              .194,
              die.z,
              p,
              0,
            );
            expect(outgoing.pick(p[0], p[1]) != null, edge < .5);
          }
        }
        draw(scene, .1);
        expect(scene.orbit.panX, closeTo(-28, .001));
        expect(scene.orbit.panY, closeTo(16, .001));
        scene.goTo(0);
        draw(scene, .6);
        expect(scene.orbit.panX, closeTo(60, .001));
        expect(scene.orbit.panY, closeTo(-30, .001));
        expect(scene.orbit.zoom, closeTo(1.22, .001));
        scene.onGameResize(Vector2(320, 240));
      }
    },
  );

  test('the first pan or pinch starts at the visible How It Works scale', () {
    final scene = ExplorerScene()..onGameResize(Vector2(320, 320));
    addTearDown(scene.onDispose);
    scene.showFlow(true);
    draw(scene, .6);
    final initial = scene.orbit.focal;
    for (final factor in [1.0, 1.15, .95]) {
      scene.reset();
      draw(scene, .6);
      expect(scene.orbit.focal, closeTo(initial, .001));
      scene.move(83, 0, 1, false);
      draw(scene, 0);
      final focal = scene.orbit.focal;
      final pan = scene.orbit.panX;
      scene.move(4, -2, factor, true);
      draw(scene, 0);
      expect(scene.orbit.focal, closeTo(focal * factor, .001));
      expect(scene.orbit.panX, closeTo(pan * factor + 4, .001));
      scene.move(0, 0, 1.1, true);
      draw(scene, 0);
      expect(scene.orbit.focal, closeTo(focal * factor * 1.1, .001));
      scene.selectStep(0);
      draw(scene, .6);
      expect(scene.orbit.focal, closeTo(initial, .001));
    }
  });

  test('How It Works borrows the viewport without losing selection, layers or trace', () {
    final scene = ExplorerScene(refined: true)..onGameResize(Vector2(320, 300));
    addTearDown(scene.onDispose);
    scene.toggleLayers();
    draw(scene, .8);
    scene.move(12, 8, 1.08, true);
    final zoom = scene.orbit.zoom;
    scene.showFlow(true);
    scene.move(11, -17, 2, true);
    scene.onGameResize(Vector2(450, 480));
    scene.reset();
    scene.back();
    expect(scene.expanded, isTrue);
    expect((scene.mesh as PackageMesh).lidLift, greaterThan(2));
    expect(scene.orbit.zoom, zoom);
    expect(scene.orbit.panX, closeTo(18, .001));
    scene.reset();
    scene.openSite(0, 0);
    draw(scene, .6);
    scene.move(9, 3, 1.1, true);
    final alus = coreParts.firstWhere((part) => part.unitLabel == 'ALU');
    scene.select(alus, index: 2);
    draw(scene, .2);
    scene.showFlow(true);
    scene.selectStep(3);
    scene.onGameResize(Vector2(320, 300));
    scene.showFlow(false);
    expect(scene.focusTitle, 'ALU 3 of 6');
    expect(scene.orbit.zoom, closeTo(2.65, .001));
    scene.back();
    draw(scene, .6);
    expect(scene.orbit.panX, closeTo(6, .001));
    scene.startTrace(load: true);
    scene.seekTrace(4);
    scene.playTrace();
    scene.showFlow(true);
    draw(scene, 12);
    scene.back();
    expect(scene.trace!.playing, isFalse);
    expect(scene.trace!.index, 4);
    expect(scene.trace!.load, isTrue);
    expect(scene.level, Level.core);
  });

  test(
    'manual pan cancels focus and survives resize in all three orbit views',
    () {
      final scene = ExplorerScene()..onGameResize(Vector2(360, 240));
      final work = WorkloadGame()..onGameResize(Vector2(360, 240));
      final lab = InstructionGame(labExample)..onGameResize(Vector2(360, 240));
      addTearDown(scene.onDispose);
      addTearDown(work.onDispose);
      addTearDown(lab.onDispose);
      scene.select(packageParts.last);
      draw(scene, .2);
      scene.move(20, 15, 1.2, true);
      work.move(20, 15, 1, true);
      work.move(0, 0, 1.2, true);
      lab.move(20, 15, 1, true);
      lab.move(0, 0, 1.2, true);
      final x = scene.orbit.panX;
      final zoom = scene.orbit.zoom;
      for (final game in <Game>[scene, work, lab]) {
        game.onGameResize(Vector2(480, 600));
        game.update(1);
      }
      expect(scene.orbit.panX, closeTo(x * 2, .001));
      expect(scene.orbit.zoom, zoom);
      for (final view in [work.orbit, lab.orbit]) {
        expect(view.panX, closeTo(48, .001));
        expect(view.panY, closeTo(36, .001));
      }
    },
  );

  test(
    'a failed shader load leaves Canvas, picking and navigation usable',
    () async {
      final scene = ExplorerScene(
        refined: true,
        loadFinish: () async => throw StateError('test unavailable'),
      )..onGameResize(Vector2(360, 400));
      addTearDown(scene.onDispose);
      await scene.onLoad();
      draw(scene, .1);
      expect(scene.mesh, isA<PackageMesh>());
      expect(scene.mesh, isNot(isA<RefinedPackage>()));
      scene.tap(const Offset(180, 200));
      expect(scene.selected, packageParts.first);
      scene.enter();
      draw(scene, .6);
      scene.back();
      draw(scene, .6);
      expect(scene.mesh.pick(180, 200), packageParts.first.name);
    },
  );

  test('a late shader waits for a return to finish and uses current size and light', () async {
    final gate = Completer<PackageFinish>();
    final scene = ExplorerScene(refined: true, loadFinish: () => gate.future)
      ..onGameResize(Vector2(320, 480));
    addTearDown(scene.onDispose);
    final loading = scene.onLoad();
    scene.select(packageParts.first);
    scene.enter();
    draw(scene, .6);
    scene.back();
    draw(scene, .2);
    scene.pixelRatio = 3;
    scene.onGameResize(Vector2(390, 440));
    scene.aimLight(-.5);
    final finish = await PackageFinish.load();
    gate.complete(finish);
    await loading;
    expect(scene.mesh, isNot(isA<RefinedPackage>()));
    draw(scene, .5);
    expect((scene.mesh as RefinedPackage).finish, same(finish));
    expect(finish.bounds, const Rect.fromLTWH(0, 0, 390, 440));
    expect(finish.pixelRatio, 3);
    expect(finish.light, closeTo(-.5, .001));
    expect(scene.mesh.pick(195, 220), packageParts.first.name);
    scene.select(packageParts.first);
    scene.enter();
    draw(scene, .12);
    scene.back();
    draw(scene, .6);
    expect(scene.mesh, isA<RefinedPackage>());
  });

  test(
    'a shader received after disposal releases its atlas and shader',
    () async {
      final gate = Completer<PackageFinish>();
      final scene = ExplorerScene(refined: true, loadFinish: () => gate.future)
        ..onGameResize(Vector2(320, 480));
      final loading = scene.onLoad();
      scene.onDispose();
      final finish = await PackageFinish.load();
      gate.complete(finish);
      await loading;
      expect(finish.atlas.debugDisposed, isTrue);
      expect(finish.shader.debugDisposed, isTrue);
    },
  );

  test('foregrounding respects route pauses and deferred resume requests', () {
    for (final game in <Game>[
      ExplorerScene(),
      WorkloadGame(),
      InstructionGame(labExample),
      SimulationGame(),
    ]) {
      addTearDown(game.onDispose);
      game.lifecycleStateChange(AppLifecycleState.inactive);
      expect(game.paused, isTrue);
      game.lifecycleStateChange(AppLifecycleState.hidden);
      game.resumeEngine();
      expect(game.paused, isTrue);
      game.lifecycleStateChange(AppLifecycleState.resumed);
      expect(game.paused, isFalse);
      game.pauseEngine();
      game.lifecycleStateChange(AppLifecycleState.paused);
      game.lifecycleStateChange(AppLifecycleState.resumed);
      expect(game.paused, isTrue);
      game.resumeEngine();
      expect(game.paused, isFalse);
    }
  });

  testWidgets(
    'leaving the app pauses an automatic tour without skipping stops',
    (tester) async {
      useMemoryLearningStore(tester);
      final book = Learning();
      await tester.pumpWidget(MyApp(learning: book));
      for (final target in [
        find.text('Learn'),
        find.text('Guided tour'),
        find.byTooltip('Auto-advance'),
      ]) {
        await tester.tap(target);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 45));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(book.checkpoint, 0);
      expect(find.byTooltip('Auto-advance'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(book.checkpoint, 1);
      expect((await Learning.read()).checkpoint, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
