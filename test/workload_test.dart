import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('both CCDs map six enabled cores to distinct, stable IDs', () {
    expect(coreSites.map((s) => s.name).toSet(), hasLength(16));
    for (int die = 0; die < 2; die++) {
      final sites = coreSites.where((s) => s.ccd == die);
      expect(sites.where((s) => s.core == null).map((s) => s.site), [3, 6]);
      expect(
        sites.map((s) => s.core).whereType<int>(),
        List.generate(6, (id) => die * 6 + id),
      );
    }
  });

  test('four distinct presets account for all cores and fabric replies', () {
    final runs = CpuPreset.values.map(WorkloadRun.preset).toList();
    expect(runs.map((r) => r.operations).toSet(), hasLength(4));
    expect(runs[1].frames.first.active, 12);
    expect(runs[3].memory, greaterThan(runs[1].memory));
    expect(runs[3].reads, 60);
    expect(runs[1].reads, 0);
    expect(runs[1].queued, greaterThan(0));
    for (final r in runs) {
      var issued = 0, responses = 0;
      for (final f in r.frames) {
        expect(f.active + f.waiting + f.idle, 12);
        expect(
          f.idle,
          f.cores.where((c) => c.activity == Activity.idle).length,
        );
        issued += f.cores.where((c) => c.issued != null).length;
        responses += f.returns;
      }
      expect(issued, r.operations);
      expect(responses, r.reads);
    }
  });

  test('RAM lookup, request, service, response and fill use one clock', () {
    final r = WorkloadRun.sandbox([Instruction.ram]);
    final f = r.frames;
    expect(f.length, 8);
    expect(f[0].cores.first.l1, 1);
    expect(f[1].cores.first.l2, 1);
    expect(f[2].l3, [1, 0]);
    expect(f[3].requests, [1, 0]);
    expect(f[4].io, 1);
    expect(f[4].cores.first.l1, 0);
    expect(f[5].io, 1);
    expect(f[6].replies, [1, 0]);
    expect(f[6].l3, [0, 0]);
    expect(f[7].l3, [1, 0]);
    expect(f[7].cores.first.l1, 1);
  });

  test('independent work passes a blocked multiply and input edits rebuild the run', () {
    final input = [...sampleProgram];
    final r = WorkloadRun.sandbox(input);
    input[0] = Instruction.l1;
    final fast = WorkloadRun.sandbox(input);
    expect(r.code!.first, Instruction.ram);
    expect(r.sandboxOps.map((s) => s.start), [0, 8, 1, 2]);
    expect(r.sandboxOps.map((s) => s.result), [7, 14, 5, 6]);
    expect(r.frames[3].memory, 1);
    expect(fast.frames.length, lessThan(r.frames.length));
    expect(
      WorkloadRun.sandbox([Instruction.mul, Instruction.add]).dependency,
      2,
    );
    expect(() => WorkloadRun.sandbox([]), throwsArgumentError);
    expect(
      () => WorkloadRun.sandbox(List.filled(9, Instruction.add)),
      throwsArgumentError,
    );
  });

  test('the fifth operation waits for a slot in the four-operation window', () {
    final run = WorkloadRun.sandbox([
      Instruction.ram,
      Instruction.mul,
      Instruction.add,
      Instruction.add,
      Instruction.independent,
    ]);
    final last = run.sandboxOps.last;
    expect(last.admitted, 8);
    expect(last.start, 9);
    expect(run.frames[7].queued, 0);
    expect(run.frames[8].queued, 1);
    expect(run.frames[9].cores.first.issued, same(last));
  });

  test('pause, seek, speed and replay preserve exact snapshots', () {
    final c = WorkloadClock(WorkloadRun.preset(CpuPreset.memory));
    c.toggle();
    c.advance(2.25);
    expect(c.position, 4.5);
    final before = c.frame;
    c.toggle();
    expect(c.advance(3), isFalse);
    expect(c.position, 4.5);
    c.seek(1);
    expect(c.playing, isFalse);
    c.speed = 2;
    c.toggle();
    c.advance(.75);
    expect(c.frame, same(before));
    c.advance(100);
    expect(c.ended, isTrue);
    expect(c.playing, isFalse);
    c.toggle();
    expect(c.position, 0);
    expect(c.playing, isTrue);
  });

  testWidgets('tilted activity map picks both CCDs and disabled sites', (
    tester,
  ) async {
    final game = WorkloadGame()..onGameResize(Vector2(360, 400));
    final p = Float32List(2);
    for (final yaw in [0.0, .5, -.7]) {
      game.orbit.yaw = yaw;
      final rec = ui.PictureRecorder();
      game.render(ui.Canvas(rec));
      rec.endRecording().dispose();
      for (final s in coreSites) {
        game.orbit.project(
          WorkloadGame.siteX(s),
          .2,
          WorkloadGame.siteZ(s),
          p,
          0,
        );
        game.tap(Offset(p[0], p[1]));
        expect(game.selected, same(s));
      }
      game.toggleView(WorkloadView.cache);
    }
    game.onDispose();
  });

  testWidgets('Lab edits refresh a loaded sandbox and leave presets intact', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> frames() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pump();
      await tester.tap(find.text(label));
      await frames();
    }

    Future<void> edit(Instruction op) async {
      await tap('Lab');
      await tap('Edit');
      await tap('Clear');
      await tap(op.label);
      await tap('Load sequence');
      await tester.binding.handlePopRoute();
      await frames();
    }

    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tap('Workloads');
    final game = tester
        .state<GameWidgetState<WorkloadGame>>(
          find.byType(GameWidget<WorkloadGame>),
        )
        .currentGame;
    final preset = game.clock.run;
    game.seek(2);
    await edit(Instruction.ram);
    expect(game.clock.run, same(preset));
    expect(game.clock.index, 2);
    await tap('Sandbox');
    await tap('Load sequence');
    expect(game.clock.run.code, [Instruction.ram]);
    game.seek(4);
    await edit(Instruction.add);
    expect(game.clock.run.code, [Instruction.add]);
    expect(game.clock.index, 0);
    expect(game.clock.last, 0);
    await tap('Compare');
    expect(find.text('Current · ADD +1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'workload controls survive resize and compare with a custom sequence',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pump();
        await tester.tap(find.text(text));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
      }

      await tester.pumpWidget(const MyApp());
      await tester.pump();
      await tap('Workloads');
      final view = find.byType(GameWidget<WorkloadGame>);
      final game = tester
          .state<GameWidgetState<WorkloadGame>>(view)
          .currentGame;
      await tap('Gaming');
      await tap('Memory-intensive');
      expect(game.clock.run.preset, CpuPreset.memory);
      await tap('Cache map');
      expect(game.view, WorkloadView.cache);
      await tap('Heat');
      expect(game.view, WorkloadView.thermal);
      expect(find.text('Simulated heat'), findsOneWidget);
      await tap('Heat');
      expect(game.view, WorkloadView.activity);
      await tap('Play');
      await tap('Pause');
      await tester.tap(find.byTooltip('Next tick'));
      await tester.pump();
      final index = game.clock.index;
      expect(index, greaterThan(0));
      for (final size in [
        const Size(1, 1),
        const Size(320, 480),
        const Size(390, 820),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(game.clock.index, index);
      }
      await tap('Compare');
      expect(find.text('RAM reads'), findsOneWidget);
      await tap('Pin current as baseline');
      await tap('Sandbox');
      await tap('Clear');
      await tap('ADD +1');
      await tap('Load sequence');
      expect(game.clock.run.code, [Instruction.add]);
      expect(game.clock.last, 0);
      await tap('Compare');
      expect(find.text('Memory-intensive'), findsNWidgets(2));
      expect(find.text('Current · ADD +1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
