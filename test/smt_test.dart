import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/smt.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart' show SizedBox;

void main() {
  testWidgets('system reduced motion preserves the SMT lesson clock', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('SMT'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Competing'));
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Play schedule'));
    await tester.pump();
    await tester.tap(find.byTooltip('Play schedule'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('Step 2/12'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('all placements issue the same work in order with exclusive slots', () {
    for (final pairing in Pairing.values) {
      for (final mode in Placement.values) {
        final run = ThreadRun(pairing, mode);
        expect(
          run.steps.where((s) => s.a.issued).map((s) => s.a.request),
          List.filled(6, Slot.integer),
        );
        expect(
          run.steps.where((s) => s.b.issued).map((s) => s.b.request),
          pairing.second,
        );
        for (final s in run.steps) {
          expect(s.a.issued || s.b.issued, isTrue);
          if (mode != Placement.separate && s.a.issued && s.b.issued) {
            expect(s.a.request, isNot(s.b.request));
          }
        }
        expect(run.steps.length + run.overlap, 12);
        if (mode == Placement.serial) expect(run.steps.length, 12);
        if (mode == Placement.separate) expect(run.steps.length, 6);
      }
    }
  });
  test('SMT alternates winners and permits complementary work together', () {
    final same = ThreadRun(Pairing.competing, Placement.smt);
    expect(same.waits, 11);
    expect(same.overlap, 0);
    for (int i = 0; i < same.steps.length; i++) {
      expect(same.steps[i].a.issued, i.isEven);
    }
    final other = ThreadRun(Pairing.complementary, Placement.smt);
    expect(other.waits, 0);
    expect(other.overlap, 6);
    final mixed = ThreadRun(Pairing.mixed, Placement.smt);
    expect(mixed.overlap, inExclusiveRange(0, 6));
  });
  testWidgets(
    'SMT playback, resize and switching placements keep the correct schedule',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MyApp(refined: true));
      await tester.tap(find.text('SMT'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Competing'));
      await tester.pump();
      expect(find.text('Step 1/12'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Play schedule'));
      await tester.pump();
      await tester.tap(find.byTooltip('Play schedule'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text('Step 2/12'), findsOneWidget);
      await tester.tap(find.byTooltip('Pause schedule'));
      await tester.binding.setSurfaceSize(const Size(1, 1));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(390, 820));
      await tester.pump();
      expect(find.text('Step 2/12'), findsOneWidget);
      await tester.ensureVisible(find.text('Two cores'));
      await tester.pump();
      await tester.tap(find.text('Two cores'));
      await tester.pump();
      expect(find.text('Step 1/6'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
