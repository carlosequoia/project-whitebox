import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/explorer/lessons.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:game1_betabuild/overlays/comparison_screen.dart';
import 'package:game1_betabuild/overlays/cpu_theme.dart';
import 'package:game1_betabuild/overlays/experiments_sheet.dart';
import 'package:game1_betabuild/overlays/explorer_screen.dart';
import 'package:game1_betabuild/overlays/instruction_screen.dart';
import 'package:game1_betabuild/overlays/lesson_screen.dart';
import 'package:game1_betabuild/overlays/policy_lab.dart';
import 'package:game1_betabuild/overlays/simulation_screen.dart';
import 'package:game1_betabuild/overlays/smt_screen.dart';
import 'package:game1_betabuild/overlays/workload_sheets.dart';
import 'package:game1_betabuild/overlays/workload_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final screen in [
    'Cycles',
    'Instructions',
    'Workloads',
    'Live',
    'Lessons',
  ]) {
    testWidgets(
      '$screen playback keeps full-size tap targets on a short phone',
      (tester) async {
        final view = tester.view;
        view.devicePixelRatio = 3;
        view.physicalSize = const Size(960, 1440);
        addTearDown(view.resetDevicePixelRatio);
        addTearDown(view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final page = switch (screen) {
          'Cycles' => const SimulationScreen(),
          'Instructions' => InstructionScreen(onProgram: (_) {}),
          'Lessons' => LessonScreen(
            session: LessonSession()..answers[0] = 'ADD',
          ),
          _ => WorkloadScreen(live: screen == 'Live'),
        };
        await tester.pumpWidget(MaterialApp(theme: cpuTheme, home: page));
        await tester.pump(const Duration(milliseconds: 100));
        final unit = switch (screen) {
          'Cycles' => 'cycle',
          'Lessons' => 'snapshot',
          _ => 'tick',
        };
        final next = find.byTooltip('Next $unit');
        for (final scale in [1.0, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pump();
          await tester.ensureVisible(next);
          await tester.pump();
          for (final control in [
            next,
            find.byTooltip('Previous $unit'),
            if (screen == 'Cycles') find.widgetWithText(TextButton, 'L1'),
            if (screen == 'Lessons')
              find.widgetWithText(TextButton, 'Simulate'),
          ]) {
            final rect = tester.getRect(control);
            expect(
              rect.shortestSide,
              greaterThanOrEqualTo(47.99),
              reason: '$screen at $scale, $control is $rect',
            );
          }
        }
        await tester.tap(next);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'short simulator jumps between setup and the last row without changing the cycle',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: const SimulationScreen(initialCycle: 4),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      final diagram = find.byType(GameWidget<SimulationGame>);
      final next = find.byTooltip('Next cycle');
      final buttonPosition = tester.getCenter(next);
      final firstTop = tester.getTopLeft(diagram).dy;
      await tester.tap(find.byTooltip('Show instruction rows'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(
        tester.getBottomLeft(diagram).dy,
        lessThan(
          tester.getTopLeft(find.byTooltip('Show cache and settings')).dy + 1,
        ),
      );
      expect(tester.getCenter(next), buttonPosition);
      expect(find.textContaining('Cycle 4 /'), findsOneWidget);
      await tester.tap(next);
      await tester.pump();
      await tester.tap(find.byTooltip('Show cache and settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(tester.getTopLeft(diagram).dy, closeTo(firstTop, .1));
      expect(find.textContaining('Cycle 5 /'), findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(390, 820));
      await tester.pump();
      await tester.pump();
      expect(find.byTooltip('Show instruction rows'), findsNothing);
      expect(find.textContaining('Cycle 5 /'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('dense instruction rows announce and adjust one tick at a time', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: cpuTheme,
        home: InstructionScreen(
          program: List.filled(8, Instruction.ram),
          onProgram: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final timeline = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('Operation 1,') ?? false),
    );
    await tester.ensureVisible(timeline);
    await tester.pump();
    Semantics row() => tester.widget<Semantics>(timeline);
    expect(tester.getSize(timeline).height, greaterThanOrEqualTo(48));
    expect(row().properties.onDecrease, isNull);
    expect(row().properties.value, contains('Tick 1'));
    expect(row().properties.value, contains('L1 misses'));
    final next = row().properties.increasedValue;
    row().properties.onIncrease!();
    await tester.pump();
    expect(row().properties.value, next);
    expect(next, contains('L2 misses'));
    expect(find.text('Unpin #1'), findsOneWidget);
    row().properties.onDecrease!();
    await tester.pump();
    expect(row().properties.value, contains('Tick 1'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'tick groups follow the selected position and keep the last tick reachable',
    (tester) async {
      final view = tester.view;
      view.devicePixelRatio = 1;
      view.physicalSize = const Size(320, 480);
      addTearDown(view.resetPhysicalSize);
      addTearDown(view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: InstructionScreen(
            program: List.filled(8, Instruction.ram),
            onProgram: (_) {},
          ),
        ),
      );
      await tester.pump();
      Future<void> tap(Finder item) async {
        await tester.ensureVisible(item);
        await tester.pump();
        await tester.tap(item);
        await tester.pump();
      }

      expect(find.text('Ticks 1–3 of 19'), findsOneWidget);
      final cell = find.byTooltip('Operation 1, tick 3');
      expect(tester.getSize(cell).shortestSide, greaterThanOrEqualTo(48));
      await tap(cell);
      expect(find.text('Tick 3/19'), findsOneWidget);
      await tap(find.byTooltip('Next tick'));
      expect(find.text('Ticks 4–6 of 19'), findsOneWidget);
      for (int i = 0; i < 5; i++) {
        await tap(find.byTooltip('Later ticks'));
      }
      expect(find.text('Tick 19/19'), findsOneWidget);
      await tap(find.byTooltip('Operation 8, tick 19'));
      expect(find.text('Unpin #8'), findsOneWidget);
      view.physicalSize = const Size(390, 820);
      await tester.pump();
      expect(find.text('Tick 19/19'), findsOneWidget);
      expect(find.byTooltip('Operation 8, tick 19'), findsOneWidget);
      await tap(find.byTooltip('Earlier ticks'));
      expect(find.text('Tick 13/19'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'enlarged captions show two whole lines and restart at the next cycle',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: cpuTheme,
          home: const SimulationScreen(initialCycle: 12),
        ),
      );
      await tester.pump();
      final caption = find.textContaining('MUL still waits for R1');
      final area = find
          .ancestor(of: caption, matching: find.byType(SingleChildScrollView))
          .first;
      expect(tester.getSize(area).height, greaterThanOrEqualTo(68));
      expect(
        find.ancestor(
          of: caption,
          matching: find.byWidgetPredicate(
            (w) =>
                w is RawScrollbar &&
                w.thumbVisibility == true &&
                w.thumbColor == ink,
          ),
        ),
        findsWidgets,
      );
      await tester.drag(area, const Offset(0, -90));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byTooltip('Next cycle'));
      await tester.pump();
      final next = find.textContaining('MUL starts with R1');
      expect(Scrollable.of(tester.element(next)).position.pixels, 0);
      await tester.pumpWidget(
        MaterialApp(theme: cpuTheme, home: const WorkloadScreen()),
      );
      await tester.pump();
      final tick = tester.getRect(find.textContaining('Tick 1 /'));
      final fabric = tester.getRect(find.textContaining('Fabric ↓'));
      expect(fabric.left - tick.right, greaterThanOrEqualTo(6));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final lab in ['SMT', 'Branches', 'Cache', 'Experiments']) {
    testWidgets('$lab timeline keeps all steps tappable on a narrow phone', (
      tester,
    ) async {
      final view = tester.view;
      view.devicePixelRatio = 3;
      view.physicalSize = const Size(960, 1440);
      addTearDown(view.resetDevicePixelRatio);
      addTearDown(view.resetPhysicalSize);
      final game = SimulationGame();
      addTearDown(game.onDispose);
      final page = switch (lab) {
        'SMT' => const SmtScreen(),
        'Experiments' => Scaffold(body: ExperimentsSheet(game: game)),
        _ => const PolicyLab(Source.ram),
      };
      await tester.pumpWidget(MaterialApp(theme: cpuTheme, home: page));
      if (lab == 'SMT') {
        await tester.tap(find.text('Competing'));
        await tester.pump();
      }
      if (lab == 'Cache') {
        await tester.tap(find.text('Cache'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
        await tester.pump();
      }
      final cells = lab == 'SMT'
          ? find.byWidgetPredicate(
              (w) =>
                  w is Semantics &&
                  (w.properties.label?.startsWith('Thread ') ?? false),
            )
          : find.byType(StepCell);
      expect(cells, findsWidgets);
      for (final size in [
        const Size(320, 480),
        const Size(360, 640),
        const Size(390, 820),
      ]) {
        view.physicalSize = size * view.devicePixelRatio;
        await tester.pump();
        for (final cell in tester.renderObjectList<RenderBox>(cells)) {
          expect(
            cell.size.shortestSide,
            greaterThanOrEqualTo(48),
            reason: '$lab at $size',
          );
        }
      }
      final target = cells.last;
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
      if (lab == 'SMT') {
        expect(find.text('Step 12/12'), findsOneWidget);
      } else {
        expect(tester.widget<StepCell>(target).current, isTrue);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('compact tools remain usable at double text size', (
    tester,
  ) async {
    final view = tester.view;
    view.devicePixelRatio = 3;
    view.physicalSize = const Size(960, 1440);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );

    Future<void> transition() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
    }

    for (final screen in [
      ExplorerScreen(refined: true, site: coreSites.first),
      InstructionScreen(onProgram: (_) {}),
      const ComparisonScreen(),
      Scaffold(body: InstructionEditor(sampleProgram)),
      const SimulationScreen(),
    ]) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
      await transition();
      expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
      if (screen is SimulationScreen) {
        final next = find.byTooltip('Next cycle');
        await tester.tap(find.text('X = 7'));
        await tester.pump();
        expect(find.text('X = 4'), findsOneWidget);
        // The settings can scroll away so the diagram has room. The
        // transport stays visible and advances the same simulation.
        final position = tester.getCenter(next);
        final diagram = find.byType(GameWidget<SimulationGame>);
        final top = tester.getTopLeft(diagram).dy;
        await tester.drag(find.text('X = 4'), const Offset(0, -180));
        await tester.pump(const Duration(milliseconds: 450));
        expect(tester.getTopLeft(diagram).dy, lessThan(top - 90));
        expect(tester.getBottomLeft(diagram).dy, greaterThan(180));
        expect(tester.getCenter(next), position);
        await tester.tap(next);
        await tester.pump();
        expect(find.textContaining('Cycle 1 /'), findsOneWidget);
      }
      navigator.pop();
      await transition();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
