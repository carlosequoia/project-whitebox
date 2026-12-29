import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/instruction_game.dart';
import 'package:game1_betabuild/explorer/instruction_lab.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'independent work can bypass a stalled multiply but retires in order',
    () {
      final lab = InstructionLab();
      final a = lab.plans.first, b = lab.plans.last;
      expect(a.ops.map((s) => s.start), [0, 8, 9, 10]);
      expect(b.ops.map((s) => s.start), [0, 8, 1, 2]);
      expect(a.ticks, 13);
      expect(b.ticks, 11);
      expect(a.result, 10);
      expect(b.result, a.result);
      expect(b.utilization, 36);
      expect(b.unused, 7);
      expect(a.phase(2, 1), OpPhase.order);
      expect(b.phase(1, 1), OpPhase.input);
      expect(b.phase(2, 1), OpPhase.issue);
      expect(b.phase(2, 2), OpPhase.ready);
      expect(b.retiredAt, [8, 11, 11, 11]);
      expect(b.phase(2, 11), OpPhase.retired);
      expect(b.describe(1, 2), contains('#1'));
    },
  );

  test('each strategy respects dependencies, window size and single issue for mixed programs', () {
    for (final op in Instruction.values) {
      final code = [
        op,
        Instruction.mul,
        Instruction.add,
        Instruction.l2,
        op,
        Instruction.independent,
        Instruction.add,
        Instruction.mul,
      ];
      final lab = InstructionLab(code);
      expect(
        lab.plans.first.ops.map((s) => s.result),
        lab.plans.last.ops.map((s) => s.result),
      );
      for (final plan in lab.plans) {
        expect(plan.issued.where((i) => i >= 0).toSet(), hasLength(8));
        for (final (i, s) in plan.ops.indexed) {
          if (i >= 4) {
            expect(s.admitted, greaterThanOrEqualTo(plan.ops[i - 4].end));
          }
          if (i > 0 && s.op.dependent) {
            expect(s.start, greaterThanOrEqualTo(plan.ops[i - 1].end));
          }
          for (int t = 0; t < plan.ticks; t++) {
            expect(plan.describe(i, t), isNot(contains('#0')));
          }
        }
      }
    }
    final tied = InstructionLab([
      Instruction.ram,
      Instruction.add,
      Instruction.mul,
    ]);
    expect(tied.plans.first.ticks, tied.plans.last.ticks);
    expect(() => tied.load([]), throwsArgumentError);
    expect(
      () => tied.load(List.filled(9, Instruction.mul)),
      throwsArgumentError,
    );
  });

  test(
    'pause, step, clamp, single-tick replay and elapsed time are deterministic',
    () {
      final lab = InstructionLab()..toggle();
      lab.advance(1.3);
      lab.advance(.9);
      expect(lab.tick, 2);
      expect(lab.fraction, closeTo(.2, .001));
      lab.toggle();
      lab.advance(50);
      expect(lab.tick, 2);
      lab.select(IssueMode.ordered);
      lab.seek(12);
      lab.select(IssueMode.window);
      expect(lab.tick, 10);
      lab.load([Instruction.l1]);
      lab.toggle();
      expect(lab.advance(10), isTrue);
      expect(lab.ended, isTrue);
      lab.toggle();
      expect(lab.position, 0);
      expect(lab.playing, isTrue);
    },
  );

  test('tilted core routes render through completion and tapping L2 seeks the load', () {
    final game = InstructionGame(Instruction.values)
      ..onGameResize(Vector2(360, 300));
    addTearDown(game.onDispose);
    game.move(28, 10, 1.1, false);
    void draw() {
      final r = ui.PictureRecorder();
      game.render(ui.Canvas(r));
      r.endRecording().dispose();
    }

    for (final mode in IssueMode.values) {
      game.lab.select(mode);
      for (int i = 0; i < game.lab.code.length; i++) {
        game.lab.pinned = i;
        game.lab.seek(0);
        game.lab.toggle();
        while (game.lab.playing) {
          draw();
          game.update(.31);
        }
        draw();
      }
    }
    final part = coreParts[10], xy = Float32List(2);
    game.orbit.project(part.x, game.mesh.surface, part.z, xy, 0);
    game.tap(Offset(xy[0], xy[1]));
    expect(game.lab.row, 1);
    expect(game.lab.tick, game.lab.plan.ops[1].start + 1);
  });

  testWidgets('edit via Trace, compare, resize and reopen from Workloads', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
    }

    Future<void> tap(String text) async {
      final f = find.text(text);
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await settle();
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settle();
    }

    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tap('Trace');
    await tap('Lab');
    expect(find.text('Instruction lab'), findsOneWidget);
    await tap('In order');
    await tap('Play');
    await tester.pump(const Duration(milliseconds: 800));
    await tap('Pause');
    await tap('Compare');
    expect(find.text('Issue comparison'), findsOneWidget);
    await back();
    await tap('Edit');
    await tap('Clear');
    await tap('ADD +1');
    await tap('Load sequence');
    expect(find.text('Tick 1/1'), findsOneWidget);
    for (final size in [
      const Size(1, 1),
      const Size(360, 640),
      const Size(390, 820),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await back();
    await tap('Workloads');
    await tap('Lab');
    expect(find.text('Tick 1/1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
