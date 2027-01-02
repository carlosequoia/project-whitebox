import 'package:flame/game.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/learning.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:game1_betabuild/overlays/cpu_theme.dart';
import 'package:game1_betabuild/overlays/power_sheet.dart';
import 'package:game1_betabuild/overlays/simulation_screen.dart';
import 'package:game1_betabuild/overlays/tour_screen.dart';
import 'package:game1_betabuild/overlays/workload_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/learning_store.dart';

void main() {
  test('Explorer surfaces use the local mono font and a hard ink shadow', () {
    expect(cpuTheme.textTheme.bodyMedium!.fontFamily, 'JetBrains Mono');
    expect(cpuTheme.textTheme.bodyMedium!.color, ink);
    expect(cpuTheme.scaffoldBackgroundColor, panel);
    final card = surface(lavender, true);
    expect(card.border!.top, const BorderSide(color: ink, width: 2));
    expect(card.borderRadius, BorderRadius.circular(6));
    expect(
      card.boxShadow!.single,
      const BoxShadow(color: ink, offset: Offset(3, 3)),
    );
    expect(surface().boxShadow, isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'a press keeps its hit area and ${reduced ? "stays fixed with reduced motion" : "moves exactly into its shadow"}',
      (tester) async {
        final dispatcher = tester.platformDispatcher;
        dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          disableAnimations: reduced,
        );
        addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
        int taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: cpuTheme,
            home: Scaffold(
              body: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton(
                      onPressed: () => taps++,
                      child: const Text('Play'),
                    ),
                    OutlinedButton(
                      onPressed: () => taps++,
                      child: const Text('Compare'),
                    ),
                    TextButton(
                      onPressed: () => taps++,
                      child: const Text('Reset'),
                    ),
                    IconButton(
                      onPressed: () => taps++,
                      icon: const Icon(Icons.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final targets = [
          find.text('Play'),
          find.text('Compare'),
          find.text('Reset'),
          find.byIcon(Icons.settings),
        ];
        for (final target in targets) {
          final centers = targets.map(tester.getCenter).toList();
          final point = tester.getCenter(target);
          final button = find
              .ancestor(of: target, matching: find.byType(InkWell))
              .first;
          final area = tester.getRect(button);
          final gesture = await tester.startGesture(point);
          await tester.pump(const Duration(milliseconds: 150));
          expect(tester.getRect(button), area);
          for (final (i, f) in targets.indexed) {
            expect(
              tester.getCenter(f),
              centers[i] +
                  (target == f && !reduced ? const Offset(3, 3) : Offset.zero),
            );
          }
          await gesture.up();
          await tester.pump(const Duration(milliseconds: 250));
          expect(tester.getCenter(target), point);
        }
        expect(taps, targets.length);
      },
    );
  }

  testWidgets(
    'current step is underlined and announced even on hit and miss fills',
    (tester) async {
      int selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => Row(
                children: [
                  for (int i = 0; i < 2; i++)
                    Expanded(
                      child: StepCell(
                        i == 0 ? 'H' : 'M',
                        label: 'Access ${i + 1}',
                        current: i == selected,
                        hit: i == 0,
                        onTap: () => update(() => selected = i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      void check(String current, String history, Color color) {
        final t = tester.widget<Text>(find.text(current));
        expect(t.style!.decoration, TextDecoration.underline);
        expect(
          tester.widget<Text>(find.text(history)).style!.decoration,
          isNull,
        );
        final parent = find
            .ancestor(of: find.text(current), matching: find.byType(Container))
            .first;
        expect(
          (tester.widget<Container>(parent).decoration! as BoxDecoration).color,
          color,
        );
        expect(
          tester.getSemantics(find.text(current)),
          matchesSemantics(
            isSelected: true,
            hasSelectedState: true,
            isButton: true,
            hasTapAction: true,
            hasFocusAction: true,
            isFocusable: true,
            label: current == 'H' ? 'Access 1\nH' : 'Access 2\nM',
          ),
        );
      }

      check('H', 'M', mint);
      await tester.tap(find.text('M'));
      await tester.pump();
      check('M', 'H', pink);
    },
    semanticsEnabled: true,
  );

  testWidgets(
    'the power chart identifies all four stroke patterns and numeric values',
    (tester) async {
      final run = WorkloadRun.live(CpuPreset.rendering);
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: Scaffold(body: PowerSheet(run, 0)),
        ),
      );
      for (final pattern in [
        'Clock, solid',
        'Power, long dashes',
        'Heat, short dashes',
        'Budget, dotted',
      ]) {
        expect(
          find.bySemanticsLabel(RegExp('$pattern, [0-9]+ percent')),
          findsOneWidget,
        );
      }
      await tester.drag(find.byType(Slider).first, const Offset(230, 0));
      await tester.pump();
      expect(find.textContaining('Tick 1 ·'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Budget, dotted, 65 percent')),
        findsOneWidget,
      );
    },
    semanticsEnabled: true,
  );

  testWidgets(
    'compact Explorer keeps room for the model and all three part buttons',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      expect(
        tester.getSize(find.byType(GameWidget<ExplorerScene>)).height,
        greaterThan(150),
      );
      for (final text in ['Heat spreader', 'Substrate', 'AM5 contacts']) {
        expect(find.text(text).hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'the lighting preference follows sheets and new routes and respects the device',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp());
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
      }

      bool reduced(Finder f) =>
          MediaQuery.disableAnimationsOf(tester.element(f));
      await tap(find.byTooltip('Studio lighting'));
      await tap(find.byTooltip('Reduce motion'));
      expect(find.byTooltip('Enable motion'), findsOneWidget);
      await tap(find.byTooltip('Close lighting'));
      await tap(find.text('Specs'));
      expect(reduced(find.text('Architecture')), isTrue);
      await tap(find.byTooltip('Close specs'));
      await tap(find.text('SMT'));
      expect(reduced(find.text('SMT lab')), isTrue);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      await tap(find.byTooltip('Studio lighting'));
      await tap(find.byTooltip('Enable motion'));
      expect(reduced(find.byTooltip('Close lighting')), isFalse);
      final platform = tester.platformDispatcher;
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      await tester.pump();
      expect(reduced(find.byTooltip('Close lighting')), isTrue);
      expect(find.byTooltip('Enable motion'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('the core popup follows a change made on the activity map', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: cpuTheme,
        home: WorkloadScreen(openSite: (_) => const SizedBox.shrink()),
      ),
    );
    await tester.pump();
    final map = tester
        .state<GameWidgetState<WorkloadGame>>(
          find.byType(GameWidget<WorkloadGame>),
        )
        .currentGame;
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
    }

    final mapView = find.byType(GameWidget<WorkloadGame>);
    final bounds = tester.getRect(mapView);
    final popup = find.byTooltip('Choose a core');
    final first = find.text('CCD 1 · Core 1');
    final second = find.text('CCD 1 · Core 2');
    await tap(popup);
    await tap(first);
    expect(map.selected?.core, 0);
    expect(tester.getRect(mapView), bounds);
    expect(tester.getRect(find.text('Inspect #1')).overlaps(bounds), isFalse);
    map.selected = coreSites.firstWhere((site) => site.core == 1);
    map.revision.value++;
    await tester.pump();
    await tap(popup);
    for (final item in [first, second]) {
      final selected = item == second;
      final row = find
          .ancestor(of: item, matching: find.byType(Container))
          .first;
      expect(tester.widget<Container>(row).color, selected ? butter : panel);
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.check)),
        selected ? findsOneWidget : findsNothing,
      );
      expect(tester.getSemantics(item), isSemantics(isSelected: selected));
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('compact layouts with the bundled font', () {
    setUpAll(() async {
      final loader = FontLoader(mono);
      for (final weight in ['Regular', 'SemiBold', 'Bold']) {
        loader.addFont(
          rootBundle.load('assets/fonts/JetBrainsMono-$weight.ttf'),
        );
      }
      await loader.load();
    });

    testWidgets(
      'the model name stays legible beside all five compact controls',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 480));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(const MyApp());
        await tester.pump();
        final name = find.textContaining('9900X');
        final text = tester.widget<Text>(name);
        final box = tester.renderObject<RenderBox>(name);
        final em =
            box.localToGlobal(Offset(0, text.style!.fontSize!)) -
            box.localToGlobal(Offset.zero);
        expect(em.dy, greaterThanOrEqualTo(12));
        expect(find.bySemanticsLabel('AMD Ryzen 9 9900X'), findsOneWidget);
        for (final label in [
          'Sound & feedback',
          'Studio lighting',
          'Choose a part',
          'Layers',
          'Reset View',
        ]) {
          expect(find.byTooltip(label).hitTestable(), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
      semanticsEnabled: true,
    );

    testWidgets(
      'compact package descriptions leave all three part controls visible',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 480));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(const MyApp());
        await tester.pump();
        for (final label in ['AM5 contacts', 'Substrate', 'Heat spreader']) {
          final button = find.widgetWithText(TextButton, label);
          await tester.tap(button);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byTooltip('Close'), findsOneWidget);
          final scroll = Scrollable.of(tester.element(button));
          expect(scroll.position.maxScrollExtent, 0, reason: label);
          expect(
            tester.getSize(find.byType(GameWidget<ExplorerScene>)).height,
            greaterThanOrEqualTo(150),
            reason: label,
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('all six tour captions fit without scrolling at 320 × 480', (
      tester,
    ) async {
      useMemoryLearningStore(tester);
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(theme: cpuTheme, home: TourScreen(Learning())),
      );
      for (int i = 0; i < 6; i++) {
        if (i > 0) {
          await tester.tap(find.text('Next'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
        }
        final caption = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        );
        final scroll = tester.state<ScrollableState>(caption);
        expect(scroll.position.maxScrollExtent, 0, reason: 'Stop ${i + 1}');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'the simulator shows both CCDs and keeps the scrubber still on resolution',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 480));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(theme: cpuTheme, home: const SimulationScreen()),
        );
        await tester.pump();
        final diagram = find.byType(GameWidget<SimulationGame>);
        final game = tester
            .state<GameWidgetState<SimulationGame>>(diagram)
            .currentGame;
        final slider = find.byType(Slider);
        final caption = find.textContaining('Illustrative cycles');
        for (final size in [const Size(320, 480), const Size(360, 640)]) {
          await tester.binding.setSurfaceSize(size);
          game.seek(0);
          await tester.pump();
          final before = tester.getRect(slider);
          game.seek(game.run.resolution.toDouble());
          await tester.pump();
          expect(tester.getRect(slider), before);
          expect(
            find.byTooltip(game.run.mispredicted ? 'Mispredicted' : 'Correct'),
            findsOneWidget,
          );
          final board = tester.getRect(diagram);
          // The network ends at y = 212 in the simulator's 404-unit diagram.
          // At 360 × 640 the instruction rows can also fit above playback.
          final height = size.height == 480 ? 212 : SimulationGame.height;
          expect(
            board.top + height * board.height / SimulationGame.height,
            lessThanOrEqualTo(tester.getTopLeft(caption).dy),
            reason: '$size',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
