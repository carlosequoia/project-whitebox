import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/cache_experiment.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('load narration follows the transfer, then the ready R1 value', () {
    for (final source in Source.values) {
      final run = CpuSimulation(source: source);
      final arrival = run.cycles[run.loadReady - 1];
      expect(
        arrival.transfers,
        contains((from: Unit.l1a, to: Unit.coreA, kind: Packet.data)),
      );
      expect(arrival.states[Op.mul.index], StateAtCycle.wait);
      expect(arrival.values[Op.load.index], isNull);
      expect(arrival.caption, contains('MUL still waits for R1'));
      final ready = run.cycles[run.loadReady];
      expect(ready.states[Op.mul.index], StateAtCycle.run);
      expect(ready.caption, contains('MUL starts with R1 = ${run.input}'));
    }
  });

  test('branch recovery and store captions follow the current cycle', () {
    for (final source in Source.values) {
      for (final input in [4, 7]) {
        for (final prediction in [false, true]) {
          final run = CpuSimulation(
            source: source,
            input: input,
            predictTaken: prediction,
          );
          final path = input == 7 ? Op.taken : Op.fall;
          final name = path.code.split(' ').first;
          final decode = run.cycles[run.resolution + 1];
          final dispatch = run.cycles[run.resolution + 2];
          expect(decode.states[Op.store.index], StateAtCycle.decode);
          expect(dispatch.states[Op.store.index], StateAtCycle.dispatch);
          expect(decode.caption, contains('Decode'));
          expect(dispatch.caption, contains('Dispatch'));
          if (run.mispredicted) {
            expect(decode.caption, contains(name));
            expect(dispatch.caption, contains(name));
          }
          final ready = run.cycles.singleWhere(
            (c) => c.states[Op.store.index] == StateAtCycle.ready,
          );
          expect(ready.retired, isNot(contains(Op.store)));
          expect(ready.caption, contains('ready'));
          expect(ready.caption, contains('X = $input'));
          final retired = run.cycles.firstWhere(
            (c) => c.retired.contains(Op.store),
          );
          expect(retired.caption, contains('retires'));
          expect(retired.first, LineState.shared);
          expect(retired.secondValue, input);
          expect(retired.memory, input);
          expect(run.cycles.last.memory, ready.values[Op.store.index]);
        }
      }
    }
  });

  test('dispatch precedes issue and recovery removes the wrong result', () {
    final run = CpuSimulation();
    final load = run.cycles.map((c) => c.states[Op.load.index]);
    expect(load.take(4), [
      StateAtCycle.fetch,
      StateAtCycle.decode,
      StateAtCycle.dispatch,
      StateAtCycle.run,
    ]);
    expect(
      run.blockedMultiply,
      greaterThan(CpuSimulation(source: Source.l1).blockedMultiply),
    );
    expect(run.loadReady, lessThan(run.resolution));
    expect(run.cycles[run.resolution - 1].values[Op.fall.index], 6);
    final flush = run.cycles[run.resolution];
    expect(flush.states[Op.fall.index], StateAtCycle.flushed);
    expect(flush.states[Op.taken.index], StateAtCycle.fetch);
    expect(flush.values[Op.fall.index], isNull);
  });

  test('cache lab refreshes recency and evicts within the selected set', () {
    final trace = traceCache([0, 2, 1, 0, 4, 1]);
    expect(trace[3].hit, isTrue);
    expect(trace[4].victim, 2);
    expect(trace[4].slots, [0, 4, 1, null]);
    expect(trace[3].slots, [0, 2, 1, null]);
    expect(trace.last.hits, 2);
    expect(traceCache(Workload.reuse.lines).last.hits, 4);
    expect(traceCache(Workload.stream.lines).last.hits, 0);
  });

  test('cache hits shorten the request path and save cycles', () {
    int previous = 0;
    for (final source in Source.values) {
      final sim = CpuSimulation(source: source);
      final route = sim.cycles
          .expand((frame) => frame.transfers)
          .where(
            (m) =>
                m.kind == Packet.request &&
                [Unit.coreA, Unit.l1a, Unit.l2a, Unit.l3a].contains(m.from),
          )
          .map((m) => m.to);
      expect(
        route,
        [Unit.l1a, Unit.l2a, Unit.l3a, Unit.fabric].take(source.index + 1),
      );
      final done = sim.cycles.indexWhere((c) => c.values[0] != null);
      expect(done, greaterThan(previous));
      previous = done;
    }
  });

  test('a ready ADD can pass a stalled load but retires after it', () {
    final sim = CpuSimulation();
    expect(sim.cycles.any((c) => c.transfers.length > 1), isTrue);
    final early = sim.cycles.firstWhere((c) => c.values[1] == 5);
    expect(early.values[0], isNull);
    expect(early.states[2], StateAtCycle.wait);
    expect(early.retired, isEmpty);
    expect(sim.cycles.last.values[2], 35);
  });

  test(
    'all 16 configurations commit only the correct path and share the store',
    () {
      for (final source in Source.values) {
        for (final input in [4, 7]) {
          final taken = input == 7;
          final expected = taken ? 4 : 6;
          for (final prediction in [false, true]) {
            final sim = CpuSimulation(
              source: source,
              input: input,
              predictTaken: prediction,
            );
            final end = sim.cycles.last;
            expect(end.retired, [
              Op.load,
              Op.add,
              Op.mul,
              Op.branch,
              taken ? Op.taken : Op.fall,
              Op.store,
            ]);
            final wrong = (taken ? Op.fall : Op.taken).index;
            expect(
              end.states[wrong],
              prediction == taken ? StateAtCycle.idle : StateAtCycle.flushed,
            );
            expect(end.values[wrong], isNull);
            expect(end.memory, expected);
            expect(end.firstValue, expected);
            expect(end.secondValue, expected);
            final modified = sim.cycles.firstWhere(
              (c) => c.first == LineState.modified,
            );
            expect(modified.second, LineState.invalid);
            expect(modified.memory, input);
            expect(modified.firstValue, expected);
            expect(
              sim.cycles.indexOf(modified),
              greaterThan(
                sim.cycles.indexWhere(
                  (c) => c.transfers.any((p) => p.kind == Packet.ack),
                ),
              ),
            );
            expect(
              sim.cycles
                  .firstWhere((c) => c.states[2] == StateAtCycle.run)
                  .values
                  .take(2),
              [input, 5],
            );
          }
          final hit = CpuSimulation(
            input: input,
            predictTaken: taken,
            source: source,
          );
          final miss = CpuSimulation(
            input: input,
            predictTaken: !taken,
            source: source,
          );
          expect(miss.last, greaterThan(hit.last));
        }
      }
    },
  );

  test('pause and rewind restore packet positions and speculative state', () {
    final sim = CpuSimulation()
      ..toggle()
      ..update(6.25);
    final before = sim.frame;
    expect(before.values[Op.fall.index], 6);
    sim.toggle();
    sim.update(2);
    expect(sim.position, 6.25);
    sim.toggle();
    sim.update(100);
    expect(sim.playing, isFalse);
    expect(sim.frame.values[Op.fall.index], isNull);
    sim.seek(6.25);
    expect(sim.frame, same(before));
    expect(sim.fraction, .25);
  });

  testWidgets(
    'simulator keeps its cycle and controls across viewport collapse',
    (tester) async {
      const phone = Size(360, 720);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = phone;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      await tester.tap(find.text('Simulate'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.text('X = 7'));
      await tester.pump();
      await tester.tap(find.byTooltip('Next cycle'));
      await tester.pump();

      for (final size in const [
        Size(1, 1),
        Size(240, 600),
        Size(640, 320),
        phone,
      ]) {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Viewport $size');
      }

      expect(find.text('X = 4'), findsOneWidget);
      expect(find.textContaining('Cycle 1 /'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.help_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Try a prediction'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.byTooltip('Next cycle'));
      await tester.pump();
      expect(find.textContaining('Cycle 2 /'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.windows,
    }),
  );

  testWidgets('open the simulator, change a scenario and rewind', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tester.tap(find.text('Simulate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final game = tester
        .state<GameWidgetState<SimulationGame>>(
          find.byType(GameWidget<SimulationGame>),
        )
        .currentGame;
    await tester.tap(find.byTooltip('Compare workloads'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Conflict'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Conflict'));
    await tester.pump();
    await tester.ensureVisible(find.text('Next access'));
    await tester.pump();
    for (int i = 0; i < 3; i++) {
      await tester.tap(find.text('Next access'));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.textContaining('Replace line 2'), findsOneWidget);
    await tester.ensureVisible(find.text('Try opposite prediction'));
    await tester.pump();
    await tester.tap(find.text('Try opposite prediction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(game.run.predictTaken, isTrue);
    await tester.tap(find.byTooltip('Compare workloads'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final branch = find.text('Branch · ${game.run.resolution}');
    await tester.ensureVisible(branch);
    await tester.pump();
    await tester.tap(branch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(game.run.index, game.run.resolution);
    expect(game.run.frame.branchTaken, isTrue);
    await tester.tap(find.text('Predict taken'));
    await tester.pump();
    await tester.tap(find.text('L1'));
    await tester.pump();
    expect(game.run.source, Source.l1);
    await tester.tap(find.text('X = 7'));
    await tester.pump();
    expect(game.run.input, 4);
    await tester.tap(find.text('Predict not taken'));
    await tester.pump();
    expect(game.run.predictTaken, isTrue);
    await tester.tap(find.byTooltip('Next cycle'));
    await tester.pump();
    expect(game.run.index, 1);
    await tester.tap(find.byTooltip('Previous cycle'));
    await tester.pump();
    expect(game.run.index, 0);
    await tester.tap(find.text('Play'));
    await tester.pump();
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(game.run.index, greaterThan(0));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(game.run.playing, isFalse);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Simulate'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
