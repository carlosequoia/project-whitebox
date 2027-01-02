import 'dart:ui';
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/core_trace.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'trace playback carries elapsed time, stops at retirement and replays',
    () {
      final trace = CoreTrace()..toggle();
      trace.tick(4.8);
      trace.tick(.3);
      expect(trace.current.part?.name, 'Dispatch');
      trace.seek(3);
      expect(trace.current.part?.repeat, 6);
      expect(trace.playing, isFalse);
      trace.toggle();
      trace.tick(50);
      expect(trace.current.title, 'Retire');
      expect(trace.current.part, isNull);
      expect(trace.playing, isFalse);
      trace.toggle();
      expect(trace.index, 0);
      expect(trace.playing, isTrue);
    },
  );

  test(
    'load trace picks both L1 visits and restores the package after a shortcut',
    () {
      final game = ExplorerScene(refined: true)
        ..onGameResize(Vector2(390, 505));
      addTearDown(game.onDispose);
      void draw(double dt) {
        game.update(dt);
        final r = PictureRecorder();
        game.render(Canvas(r));
        r.endRecording().dispose();
      }

      game.move(0, 0, 1.24, true);
      final zoom = game.orbit.zoom;
      game.startTrace(load: true);
      draw(1.5);
      expect(game.level, Level.core);
      final xy = Float32List(2);
      final cache = coreParts[9];
      game.orbit.project(cache.x, game.mesh.surface, cache.z, xy, 0);
      game.tap(Offset(xy[0], xy[1]));
      expect(game.trace!.current.title, 'L1 miss');
      game.playTrace();
      draw(.25);
      game.tap(Offset(xy[0], xy[1]));
      expect(game.trace!.playing, isFalse);
      expect(
        game.trace!.current.title,
        'L1 miss',
        reason: 'Pausing on the active cache must not skip the L2 hit.',
      );
      draw(0);
      game.tap(Offset(xy[0], xy[1]));
      expect(game.trace!.current.title, 'Refill');
      game.back();
      expect(game.trace, isNull);
      expect(game.level, Level.core);
      game.startTrace();
      game.goTo(0);
      draw(1.5);
      expect(game.trace, isNull);
      expect(game.orbit.zoom, closeTo(zoom, .0001));
      expect(game.level, Level.package);
    },
  );
  testWidgets('compact trace controls switch routes and survive resizing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp(refined: true));
    await tester.tap(find.text('Trace'));
    await tester.pump();
    await tester.tap(find.text('Try LD'));
    await tester.pump();
    await tester.tap(find.byTooltip('Next step'));
    await tester.pump();
    expect(find.textContaining('2/10'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(1, 1));
    await tester.pump();
    await tester.binding.setSurfaceSize(const Size(390, 820));
    await tester.pump();
    await tester.tap(find.byTooltip('Close trace'));
    await tester.pump();
    expect(find.text('Trace'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
