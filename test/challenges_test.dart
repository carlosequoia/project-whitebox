import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/challenges.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;

import 'support/learning_store.dart';

void main() {
  test('each target is reachable and optimal across all legal tile orders', () {
    for (final p in Puzzle.values) {
      final game = Challenge(p);
      expect(game.baseline.cost, greaterThan(p.target));
      var best = game.baseline.cost;
      void visit(List<int> order, List<int> rest) {
        if (rest.isEmpty) {
          final trial = p.evaluate(order);
          expect(trial.events, isNotEmpty);
          if (trial.cost < best) best = trial.cost;
          return;
        }
        final seen = <String>{};
        for (final i in rest) {
          if (seen.add(game.tiles[i])) {
            visit([...order, i], [...rest]..remove(i));
          }
        }
      }

      visit([], List.generate(game.tiles.length, (i) => i));
      expect(best, p.target, reason: p.label);
    }
  });

  test('swaps preserve the work and resets preserve each best result', () {
    final s = ChallengeSession();
    for (final (index, g) in s.challenges.indexed) {
      g.run();
      expect(g.solved, isFalse);
      switch (g.puzzle) {
        case Puzzle.latency:
          g
            ..tap(0)
            ..tap(3);
        case Puzzle.locality:
          g
            ..tap(2)
            ..tap(3)
            ..tap(3)
            ..tap(4);
        case Puzzle.slots:
          g
            ..tap(0)
            ..tap(2)
            ..tap(1)
            ..tap(3)
            ..tap(4)
            ..tap(5);
      }
      expect(g.result, isNull);
      expect(List.generate(g.tiles.length, g.tile), unorderedEquals(g.tiles));
      g.run();
      expect(g.result!.cost, g.puzzle.target);
      g.reset();
      expect(g.selected, isNull);
      expect(g.result, isNull);
      g.run();
      expect(g.best, g.puzzle.target);
      expect(g.attempts, 3);
      expect(s.solved, index + 1);
    }
  });

  testWidgets('reach a target from Learn and return after a resize', (
    tester,
  ) async {
    useMemoryLearningStore(tester);
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp(refined: true));
    Future<void> open(String text) async {
      await tester.tap(find.text(text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await open('Learn');
    await open('Optimization challenges');
    await tester.tap(find.text('ADD').first);
    await tester.pump();
    await tester.tap(find.text('LD ×2'));
    await tester.pump();
    await tester.ensureVisible(find.text('Run'));
    await tester.pump();
    await tester.tap(find.text('Run'));
    await tester.pump();
    expect(find.textContaining('Target met'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(1, 1));
    await tester.pump();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    await tester.pump();
    await tester.tap(find.text('Cache'));
    await tester.pump();
    expect(find.text('Keep lines close'), findsOneWidget);
    await tester.tap(find.text('Load'));
    await tester.pump();
    expect(find.textContaining('Target met'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
