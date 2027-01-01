import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/audio/sound.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:game1_betabuild/overlays/cpu_theme.dart';
import 'package:game1_betabuild/overlays/smt_screen.dart';
import 'package:game1_betabuild/overlays/sound_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// The test engine has no Android mixer. Keep the real bank and UI, and
/// observe commands at the same platform boundary used by the phone.
class _Output {
  _Output(WidgetTester tester) {
    const channel = MethodChannel('cpu_explorer/sound');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'read':
          return reading == null ? saved : await reading!.future;
        case 'save':
          if (failSave) throw PlatformException(code: 'write_failed');
          saved = call.arguments as String;
          return null;
        case 'load':
          return stalled == null ? missing : await stalled!.future;
        case 'play':
          final args = call.arguments as List;
          played.add(args.first as String);
          gain = args.last as double;
          return null;
        case 'stop':
          stops++;
          return null;
        case 'dispose':
          return null;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(() {
      sound.shutdown();
      messenger.setMockMethodCallHandler(channel, null);
    });
  }

  String? saved;
  Completer<String?>? reading;
  bool failSave = false;
  List<String> missing = [];
  Completer<List<String>>? stalled;
  final played = <String>[];
  double gain = 0;
  int stops = 0;

  Future<void> start() async {
    final ready = sound.start();
    sound.interaction();
    await ready;
    expect(sound.ready, isTrue);
  }
}

void main() {
  for (final source in Source.values) {
    testWidgets(
      'Core A ${source.label} hit wins over simultaneous traffic from Core B',
      (tester) async {
        final out = _Output(tester);
        final game = SimulationGame()..configure(source: source);
        addTearDown(game.onDispose);
        await out.start();
        final cycle = switch (source) {
          Source.l1 => 3,
          Source.l2 => 4,
          Source.l3 => 5,
          Source.ram => 7,
        };
        game.seek(cycle.toDouble());
        await tester.pump();
        expect(out.played, [source.name]);
      },
    );
  }

  for (final event in [Packet.invalidate, Packet.ack]) {
    testWidgets('coherence ${event.name} has its own sound', (tester) async {
      final out = _Output(tester);
      final game = SimulationGame();
      addTearDown(game.onDispose);
      await out.start();
      final cycle = game.run.cycles.indexWhere(
        (c) => c.transfers.any((p) => p.kind == event),
      );
      game.seek(cycle.toDouble());
      await tester.pump();
      expect(out.played, [event.name]);
    });
  }

  testWidgets('SMT contention sounds like a slot wait', (tester) async {
    final out = _Output(tester);
    await out.start();
    await tester.pumpWidget(
      MaterialApp(theme: cpuTheme, home: const SmtScreen()),
    );
    await tester.ensureVisible(find.byTooltip('Play schedule'));
    await tester.pump();
    await tester.tap(find.byTooltip('Play schedule'));
    await tester.pump();
    expect(out.played, ['wait']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a four-tick cache history never replays a past access', (
    tester,
  ) async {
    final out = _Output(tester);
    final game = WorkloadGame()
      ..setRun(WorkloadRun.sandbox([Instruction.l1, Instruction.mul]))
      ..view = WorkloadView.cache;
    addTearDown(game.onDispose);
    await out.start();
    game.seek(2);
    await tester.pump();
    expect(game.clock.frame.cores.first.l1, 1);
    expect(out.played, isEmpty);
  });

  testWidgets('one failed sample leaves other previews available', (
    tester,
  ) async {
    final out = _Output(tester)..missing = ['l1'];
    await out.start();
    sound.play(Cue.l1, preview: true);
    sound.play(Cue.l2, preview: true);
    await tester.pump();
    expect(out.played, ['l2']);
  });

  testWidgets(
    'closing during sound loading cancels the deadline and ignores late data',
    (tester) async {
      final out = _Output(tester)..stalled = Completer<List<String>>();
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(sound.ready, isFalse);
      out.stalled!.complete([]);
      await tester.pump();
      expect(sound.ready, isFalse);
      expect(out.played, isEmpty);
    },
  );

  testWidgets('a hung preference read leaves no timer after host disposal', (
    tester,
  ) async {
    final out = _Output(tester)..reading = Completer<String?>();
    await tester.pumpWidget(const SoundHost(child: SizedBox()));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(sound.ready, isFalse);
    expect(out.played, isEmpty);
    // The binding also checks for outstanding timers at teardown.
  });

  testWidgets('a delayed preference read cannot undo a fresh mute', (
    tester,
  ) async {
    final out = _Output(tester)..reading = Completer<String?>();
    final starting = sound.start();
    sound.change(power: false);
    out.reading!.complete('{"enabled":true}');
    await starting;
    expect(sound.enabled, isFalse);
    expect(out.played, isEmpty);
  });

  testWidgets('each bundled cue has a readable mono PCM sample', (
    tester,
  ) async {
    for (final asset in Cue.values.map((cue) => cue.asset).toSet()) {
      final data = await rootBundle.load('assets/sounds/$asset.wav');
      expect(data.getUint32(0), 0x52494646, reason: asset); // RIFF
      expect(data.getUint32(8), 0x57415645, reason: asset); // WAVE
      expect(data.getUint16(20, Endian.little), 1, reason: asset);
      expect(data.getUint16(22, Endian.little), 1, reason: asset);
      expect(data.getUint32(24, Endian.little), 24000, reason: asset);
      expect(data.getUint16(34, Endian.little), 16, reason: asset);
      expect(data.lengthInBytes, greaterThan(44), reason: asset);
    }
  });

  testWidgets(
    'master and per-channel gain, mute, persistence and background stop',
    (tester) async {
      final out = _Output(tester);
      await out.start();
      sound.change(level: .5);
      sound.change(channel: Channel.simulation, level: .4);
      sound.change(cue: Cue.l2, level: .5);
      sound.play(Cue.l2, preview: true);
      await tester.pump();
      expect(out.gain, closeTo(.1, .0001));
      sound.lifecycle(AppLifecycleState.paused);
      sound.play(Cue.ram, preview: true);
      await tester.pump();
      expect(out.stops, greaterThan(0));
      sound.lifecycle(AppLifecycleState.resumed);
      sound.change(channel: Channel.simulation, on: false);
      sound.play(Cue.l1, preview: true);
      sound.change(power: false);
      sound.play(Cue.tap, preview: true);
      await tester.pump();
      expect(out.played, ['l2']);
      expect(jsonDecode(out.saved!)['enabled'], isFalse);
      sound.shutdown();
      await out.start();
      expect(sound.enabled, isFalse);
      expect(sound.audible(Channel.simulation), isFalse);
      expect(sound.trim(Cue.l2), .5);
    },
  );

  testWidgets(
    'failed preference writes report session-only state and can recover',
    (tester) async {
      final out = _Output(tester)..failSave = true;
      await out.start();
      sound.change(level: .2);
      await tester.pump();
      expect(sound.saveFailed, isTrue);
      out.failSave = false;
      sound.change(level: .4);
      await tester.pump();
      expect(sound.saveFailed, isFalse);
      expect(jsonDecode(out.saved!)['levels']['master'], .4);
    },
  );

  testWidgets(
    'the compact sound sheet marks only unavailable samples and previews the rest',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final out = _Output(tester)..missing = ['startup'];
      await out.start();
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: const Scaffold(body: SoundSheet()),
        ),
      );
      expect(find.textContaining('Some sounds'), findsOneWidget);
      final count = Cue.values
          .where((c) => c.channel == Channel.interface)
          .length;
      final expand = find.text('Preview $count sounds');
      await tester.scrollUntilVisible(expand, 100, maxScrolls: 10);
      await tester.pump();
      await tester.tap(expand);
      await tester.pump();
      final button = find.byTooltip('Preview Button');
      await tester.scrollUntilVisible(button, 100, maxScrolls: 10);
      await tester.pump();
      final startup = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Preview Power on',
      );
      expect(tester.widget<IconButton>(startup).onPressed, isNull);
      out.played.clear();
      await tester.tap(button);
      await tester.pump();
      expect(out.played, ['tap']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'a scroll across a button stays silent, a confirmed tap plays exactly once',
    (tester) async {
      final out = _Output(tester);
      await out.start();
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: Scaffold(
            body: ListView(
              children: [
                const SizedBox(height: 200),
                TextButton(onPressed: () {}, child: const Text('Press me')),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      );
      final button = find.text('Press me');
      await tester.drag(button, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 300));
      expect(out.played, isEmpty);
      await tester.tap(button);
      await tester.pump();
      expect(out.played, ['tap']);
    },
  );

  testWidgets('muted timeline cells do not request Android click sounds', (
    tester,
  ) async {
    final out = _Output(tester)..saved = '{"enabled":false}';
    await out.start();
    final played = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemSound.play') played.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: cpuTheme,
        home: Scaffold(
          body: StepCell(
            'H',
            current: true,
            label: 'Hit',
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('H'));
    await tester.pump();
    expect(tapped, isTrue);
    expect(played, isEmpty);
    expect(out.played, isEmpty);
  });
}
