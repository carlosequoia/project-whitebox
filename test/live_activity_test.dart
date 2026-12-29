import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/heat_trace.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'live presets account for both streams, shared issue, cache and Fabric',
    () {
      for (final preset in CpuPreset.values) {
        final run = WorkloadRun.live(preset);
        final solo = WorkloadRun.preset(preset);
        final seen = <int>{};
        int issued = 0, returns = 0, l1 = 0, loads = 0;
        for (final frame in run.frames) {
          var waiting = 0;
          final active = [0, 0];
          for (final (id, core) in frame.cores.indexed) {
            expect(
              core.threads.where((t) => t.issued != null).length,
              lessThanOrEqualTo(1),
            );
            l1 += core.l1;
            for (final (lane, t) in core.threads.indexed) {
              if (t.issued != null) {
                seen.add(id * 2 + lane);
                issued++;
                expect(core.issued, same(t.issued));
                if (t.issued!.op.load) loads++;
              }
              if (t.activity == Activity.active) {
                active[id ~/ 6]++;
              } else if (t.activity != Activity.idle) {
                waiting++;
              }
            }
          }
          expect(frame.runningByDie, active);
          expect(frame.waitingThreads, waiting);
          expect(frame.runningThreads + waiting, lessThanOrEqualTo(24));
          returns += frame.returns;
        }
        if (preset == CpuPreset.rendering) expect(seen, hasLength(24));
        expect(issued, solo.operations * 2);
        expect(run.reads, solo.reads * 2);
        expect(returns, run.reads);
        expect(l1, 4 * (loads + returns));
      }
    },
  );

  test(
    'looping retains heat, elapsed time and pause across preset changes',
    () {
      final clock = WorkloadClock(WorkloadRun.live(CpuPreset.memory));
      final heat = HeatTrace(clock.run);
      clock.position = clock.last + .999999;
      for (int zone = 0; zone < 16; zone++) {
        expect(heat.sample(clock, zone), closeTo(heat.at(0, zone), .00001));
      }
      clock.toggle();
      clock.advance(.25);
      expect(clock.position, closeTo(.5, .00001));
      expect(clock.playing, isTrue);
      clock.seek(5);
      clock.advance(100);
      expect(clock.position, 5);
    },
  );

  testWidgets(
    'Live keeps selection, camera and speed through playback, resize and switching',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> tap(String label) async {
        final finder = find.text(label);
        await tester.ensureVisible(finder);
        await tester.pump();
        await tester.tap(finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }

      await tester.pumpWidget(const MyApp());
      await tester.pump();
      await tap('Live');
      final view = find.byType(GameWidget<WorkloadGame>);
      final game = tester
          .state<GameWidgetState<WorkloadGame>>(view)
          .currentGame;
      expect(game.clock.playing, isTrue);
      game.move(25, 0, 1.2, false);
      game.changeSpeed();
      await tester.pump(const Duration(milliseconds: 50));
      final yaw = game.orbit.yaw;
      final site = coreSites[8];
      final xy = Float32List(2);
      game.orbit.project(
        WorkloadGame.siteX(site),
        .2,
        WorkloadGame.siteZ(site),
        xy,
        0,
      );
      game.tap(Offset(xy.first, xy.last));
      await tester.pump();
      expect(game.selected, site);
      await tap('Rendering');
      await tap('Memory-intensive');
      expect(game.clock.run.preset, CpuPreset.memory);
      expect(game.clock.playing, isTrue);
      expect(game.clock.speed, 2);
      expect(game.orbit.yaw, yaw);
      expect(game.selected, site);
      expect(find.textContaining('Core 7'), findsOneWidget);
      await tap('Pause');
      await tap('Heat');
      await tap('Memory-intensive');
      await tap('Gaming');
      expect(game.clock.playing, isFalse);
      expect(game.thermal, isTrue);
      for (final size in [
        const Size(1, 1),
        const Size(360, 640),
        const Size(390, 820),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      await tap('Cache map');
      expect(game.view, WorkloadView.cache);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Live'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
