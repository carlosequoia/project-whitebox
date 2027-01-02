import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/explorer/simulation_game.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:game1_betabuild/overlays/comparison_screen.dart';
import 'package:game1_betabuild/overlays/cpu_theme.dart';
import 'package:game1_betabuild/overlays/experiments_sheet.dart';
import 'package:game1_betabuild/overlays/explorer_screen.dart';
import 'package:game1_betabuild/overlays/instruction_screen.dart';
import 'package:game1_betabuild/overlays/policy_lab.dart';
import 'package:game1_betabuild/overlays/simulation_screen.dart';
import 'package:game1_betabuild/overlays/smt_screen.dart';
import 'package:game1_betabuild/overlays/workload_sheets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
