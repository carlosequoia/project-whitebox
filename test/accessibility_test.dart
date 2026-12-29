import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reduced motion keeps navigation and playback clocks independent', () {
    final game = ExplorerScene(refined: true)
      ..onGameResize(Vector2(390, 640))
      ..reducedMotion = true;
    addTearDown(game.onDispose);
    final yaw = game.orbit.yaw;
    game.update(12);
    expect(game.orbit.yaw, yaw);
    game.select(packageParts.first);
    game.update(.01);
    expect(game.orbit.zoom, closeTo(1.16, .001));
    game.enter();
    game.update(.01);
    expect(game.inFlight, isFalse);
    game.startTrace();
    game.playTrace();
    game.update(.01);
    expect(game.trace!.index, 0);
    game.update(2.6);
    expect(game.trace!.index, 1);
  });
  testWidgets('focused viewport supports keyboard orbit, pan, zoom and reset', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    final view = find.byType(GameWidget<ExplorerScene>);
    final scene = tester
        .state<GameWidgetState<ExplorerScene>>(view)
        .currentGame;
    expect(find.bySemanticsLabel(RegExp('3D view, Package')), findsWidgets);
    await tester.tap(view);
    await tester.pump();
    final angle = scene.orbit.yaw;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(scene.orbit.yaw, greaterThan(angle));
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    expect(scene.orbit.zoom, greaterThan(1));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(scene.orbit.panX, lessThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(scene.orbit.panX, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  }, semanticsEnabled: true);
  testWidgets(
    'compact large text and system motion preference support core selection without gestures',
    (tester) async {
      final platform = tester.platformDispatcher;
      platform.textScaleFactorTestValue = 2;
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(platform.clearTextScaleFactorTestValue);
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }

      await tap(find.text('Live'));
      final game = tester
          .state<GameWidgetState<WorkloadGame>>(
            find.byType(GameWidget<WorkloadGame>),
          )
          .currentGame;
      expect(game.clock.playing, isFalse);
      await tap(find.byTooltip('Choose a core'));
      await tap(find.textContaining('CCD 1 · Core 1'));
      expect(game.selected?.core, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
