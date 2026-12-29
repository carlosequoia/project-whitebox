import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/cache_experiment.dart';
import 'package:game1_betabuild/explorer/predictor.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('prediction precedes training and the saturating counter resists one reversal', () {
    for (final source in Source.values) {
      final study = BranchStudy(source);
      final seq = study.trace(Predictor.counter, PatternRun.change.inputs);
      expect(seq.map((s) => s.before), [2, 1, 0, 0, 0, 1, 2, 3]);
      final loop = study.trace(Predictor.counter, PatternRun.loop.inputs);
      expect(loop[3].run.mispredicted, isTrue);
      expect(loop[4].run.mispredicted, isFalse);
      expect(
        study.trace(Predictor.last, PatternRun.loop.inputs)[4].run.mispredicted,
        isTrue,
      );
      expect(
        study
            .trace(Predictor.fixed, [4, 4, 4])
            .every((e) => e.run.mispredicted),
        isTrue,
      );
    }
  });
  test('an intervening hit changes only the LRU victim', () {
    final lines = Workload.conflict.lines;
    final lru = traceCache(lines);
    final fifo = traceCache(lines, policy: Replacement.fifo);
    expect(lru[3].victim, 2);
    expect(fifo[3].victim, 0);
    expect(lru[2].slots, fifo[2].slots);
    expect(fifo[4].hit, isTrue);
    expect(lru[4].hit, isFalse);
  });
  testWidgets(
    'compare policies then open the chosen misprediction at resolution',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pump();
        await tester.tap(f);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
        await tester.pump();
      }

      await tester.pumpWidget(const MyApp());
      await tap(find.text('Simulate'));
      await tap(find.byTooltip('Policy lab'));
      await tap(find.text('Cache'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.ensureVisible(find.textContaining('Evict 0'));
      await tester.pump();
      expect(find.textContaining('Evict 0'), findsOneWidget);
      await tap(find.text('Branches'));
      await tester.pump(const Duration(milliseconds: 400));
      await tap(find.text('Inspect resolution'));
      final game = tester
          .state<GameWidgetState<SimulationGame>>(
            find.byType(GameWidget<SimulationGame>),
          )
          .currentGame;
      expect(game.run.mispredicted, isTrue);
      expect(game.run.index, game.run.resolution);
      expect(game.run.input, 4);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
