import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/challenges.dart';
import 'package:game1_betabuild/explorer/heat_trace.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/overlays/challenge_screen.dart';
import 'package:game1_betabuild/overlays/cpu_theme.dart';
import 'package:game1_betabuild/overlays/smt_screen.dart';
import 'package:material_ui/material_ui.dart';

Future<ByteData> pixels(ui.Image image) async {
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
  }
}

void checkPixel(ByteData data, int width, int x, int y, Color expected) {
  final start = 4 * (width * y + x);
  for (int channel = 0; channel < 3; channel++) {
    final value = expected.toARGB32() >> (16 - 8 * channel) & 255;
    expect(
      data.getUint8(start + channel),
      closeTo(value, 3),
      reason: 'channel $channel at ($x, $y)',
    );
  }
}

void main() {
  test('heat goes from blue through cyan to yellow on a fixed scale', () {
    const heat = MetricScale.heat;
    expect(heat.at(0), const Color(0xff559fff));
    expect(heat.at(.5), const Color(0xff5ce1e5));
    expect(heat.at(1), const Color(0xffffd22c));
    for (final scale in MetricScale.values) {
      expect(scale.at(-1), scale.colors.first);
      expect(scale.at(2), scale.colors.last);
      expect(scale.at(double.nan), panel);
      expect(scale.at(.34375), same(scale.at(.34375)));
      for (final (i, stop) in scale.colors.indexed) {
        expect(scale.at(i / (scale.colors.length - 1)), stop);
      }
    }
  });

  test('all tile fills retain readable ink across each gradient', () {
    for (final scale in [
      MetricScale.heat,
      MetricScale.cache,
      MetricScale.traffic,
    ]) {
      for (int i = 0; i <= 256; i++) {
        final color = scale.at(i / 256);
        final contrast =
            (color.computeLuminance() + .05) / (ink.computeLuminance() + .05);
        expect(contrast, greaterThanOrEqualTo(4.5), reason: '${scale.name} $i');
      }
    }
  });

  testWidgets('bars share one track and a partial bar keeps its true color', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: ValueKey('bars'),
            child: SizedBox(
              width: 202,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MetricBar(scale: MetricScale.heat, value: 1, height: 20),
                  MetricBar(scale: MetricScale.heat, value: .5, height: 20),
                  MetricBar(scale: MetricScale.heat, value: 0, height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final bar in find.byType(MetricBar).evaluate()) {
      expect(bar.size!.width, 202);
    }
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('bars')),
    );
    final data = await tester.runAsync(
      () async => pixels(await boundary.toImage()),
    );
    checkPixel(data!, 202, 50, 10, MetricScale.heat.at(.2475));
    checkPixel(data, 202, 50, 30, MetricScale.heat.at(.2475));
    checkPixel(data, 202, 150, 30, panel);
    checkPixel(data, 202, 10, 50, panel);
  });

  testWidgets('the map colors modeled heat on both cores and memory service', (
    tester,
  ) async {
    const width = 480;
    final game = WorkloadGame(live: true)..onGameResize(Vector2(480, 500));
    addTearDown(game.onDispose);
    final xy = Float32List(2);
    game.toggleView(WorkloadView.thermal);
    for (final preset in [CpuPreset.rendering, CpuPreset.memory]) {
      game.choose(preset);
      game.seek(game.clock.last ~/ 2);
      final rec = ui.PictureRecorder();
      game.render(ui.Canvas(rec));
      final picture = rec.endRecording();
      final data = await tester.runAsync(
        () async => pixels(await picture.toImage(width, 500)),
      );
      picture.dispose();
      void check(double x, double z, int zone) {
        game.orbit.project(x, .2, z, xy, 0);
        final value = game.heatTrace.at(game.clock.index, zone);
        checkPixel(
          data!,
          width,
          xy[0].floor(),
          xy[1].floor(),
          MetricScale.heat.at(value),
        );
      }

      final site = coreSites.first;
      check(
        WorkloadGame.siteX(site) + .14,
        WorkloadGame.siteZ(site) - .105,
        site.core!,
      );
      check(1.22, 1.05, HeatTrace.controller);
      // Leave clearance for the full-width label in the Flutter test font.
      check(1.26, .235, HeatTrace.fabric);
    }
  });

  testWidgets(
    'SMT distinguishes the selected comparison without moving the tracks',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: cpuTheme, home: const SmtScreen()),
      );
      await tester.scrollUntilVisible(
        find.text('Two cores'),
        200,
        maxScrolls: 7,
      );
      await tester.pump();
      final bars = find.byType(MetricBar);
      expect(bars, findsNWidgets(3));
      final width = tester.getSize(bars.first).width;
      expect(width, greaterThan(150));
      for (int i = 0; i < 3; i++) {
        expect(tester.getSize(bars.at(i)).width, width);
      }
      expect(tester.widget<MetricBar>(bars.at(1)).scale, MetricScale.gain);
      await tester.ensureVisible(find.text('Two cores'));
      await tester.tap(find.text('Two cores'));
      await tester.pump();
      expect(tester.widget<MetricBar>(bars.at(1)).scale, isNull);
      expect(tester.widget<MetricBar>(bars.last).scale, MetricScale.gain);
      expect(tester.getSize(bars.last).width, width);
    },
  );

  testWidgets(
    'challenge bars report changes independently of meeting the target',
    (tester) async {
      final session = ChallengeSession();
      Future<void> run() async {
        session.current.run();
        await tester.pumpWidget(
          MaterialApp(
            theme: cpuTheme,
            home: ChallengeScreen(session: session),
          ),
        );
        await tester.pump();
      }

      MetricScale? result() =>
          tester.widget<MetricBar>(find.byType(MetricBar).last).scale;

      await run();
      expect(result(), isNull);
      expect(find.text('Same as initial'), findsOneWidget);
      session.current
        ..tap(0)
        ..tap(3);
      await run();
      expect(result(), MetricScale.gain);
      expect(find.textContaining('−3 ticks'), findsOneWidget);
      session.index = Puzzle.slots.index;
      session.current
        ..tap(1)
        ..tap(3);
      await run();
      expect(result(), MetricScale.loss);
      expect(find.textContaining('+1 step'), findsOneWidget);
    },
  );
}
