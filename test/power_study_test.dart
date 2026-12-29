import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/power_study.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'budget caps power and stronger cooling reduces heat on the same trace',
    () {
      final run = WorkloadRun.live(CpuPreset.rendering);
      final low = PowerStudy(run, budget: .1, cooling: .5);
      expect(low.samples.every((s) => s.power <= .100001), isTrue);
      expect(low.samples.any((s) => s.limit == ClockLimit.power), isTrue);
      final warm = PowerStudy(run, budget: 1, cooling: .1);
      final cool = PowerStudy(run, budget: 1, cooling: 1);
      expect(warm.samples.any((s) => s.limit == ClockLimit.heat), isTrue);
      expect(cool.samples.last.heat, lessThan(warm.samples.last.heat));
      expect(
        cool.samples.map((s) => s.demand),
        warm.samples.map((s) => s.demand),
      );
      expect(cool.samples.length, run.frames.length);
    },
  );
  testWidgets('Live opens a compact power study and resets adjustments', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    for (final label in ['Live', 'Power']) {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Power and boost'), findsOneWidget);
    for (final label in ['Cooling', 'Reset experiment']) {
      await tester.ensureVisible(find.text(label));
      await tester.pump();
      if (label == 'Cooling') {
        await tester.drag(find.byType(Slider).last, const Offset(45, 0));
      } else {
        await tester.tap(find.text(label));
      }
      await tester.pump();
    }
    expect(find.text('50%'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
