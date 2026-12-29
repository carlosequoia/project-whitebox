import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/main.dart';
import 'package:game1_betabuild/overlays/part_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await settle(tester);
  }

  Future<ExplorerScene> start(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await settle(tester);
    return tester
        .state<GameWidgetState<ExplorerScene>>(
          find.byType(GameWidget<ExplorerScene>),
        )
        .currentGame;
  }

  final chooser = find.byTooltip('Choose a part');
  Finder item(String name) =>
      find.descendant(of: find.byType(PartSheet), matching: find.text(name));

  testWidgets(
    'keyboard selection can focus the underside and restore the original zoom',
    (tester) async {
      final scene = await start(tester);
      scene.move(7, -3, 1.29, true);
      final zoom = scene.orbit.zoom;
      await tap(tester, chooser);
      final tile = item('AM5 contacts');
      await tester.ensureVisible(tile);
      Focus.of(tester.element(tile)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(scene.selected, packageParts.last);
      scene.update(1);
      expect(scene.orbit.pitch, isNegative);
      await tester.binding.handlePopRoute();
      await settle(tester);
      scene.update(1);
      expect(scene.orbit.zoom, closeTo(zoom, .001));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'part list preserves exploded ancestry and distinguishes disabled sites',
    (tester) async {
      final scene = await start(tester);
      scene.toggleLayers();
      scene.update(1);
      scene.move(8, 5, 1.25, true);
      final zoom = scene.orbit.zoom;
      await settle(tester);
      await tap(tester, chooser);
      expect(scene.paused, isTrue);
      await tap(tester, item('CCD 2'));
      expect(scene.selected, dies[1]);
      expect(scene.paused, isFalse);
      await tap(tester, find.text('Explore'));
      expect(scene.level, Level.ccd);
      await tap(tester, chooser);
      expect(item('Disabled site'), findsNWidgets(2));
      expect(item('Enabled Zen 5 core'), findsNWidgets(6));
      await tap(tester, item('Site 4'));
      expect(scene.selected, ccdParts[3]);
      expect(find.text('Explore'), findsNothing);
      await tap(tester, chooser);
      await tap(tester, item('Site 5'));
      await tap(tester, find.text('Explore'));
      expect(scene.level, Level.core);
      expect(scene.trail.last, ccdParts[4]);
      for (final level in [Level.ccd, Level.dies, Level.package]) {
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(scene.level, level);
      }
      expect(scene.expanded, isTrue);
      expect(scene.orbit.zoom, closeTo(zoom, .001));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all ALUs and AGUs are reachable at large text without tapping geometry',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final scene = await start(tester);
      scene.openSite(1, 4);
      await settle(tester);
      for (final part in coreParts.where((p) => p.repeat > 1)) {
        await tap(tester, chooser);
        for (int i = 0; i < part.repeat; i++) {
          expect(item(part.unitName(i)), findsOneWidget);
        }
        await tester.binding.setSurfaceSize(const Size(1, 1));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(320, 480));
        await tester.pump();
        await tap(tester, item(part.unitName(part.repeat - 1)));
        expect(scene.selected, part);
        expect(scene.unit, part.repeat - 1);
        expect(
          scene.focusTitle,
          '${part.unitLabel} ${part.repeat} of ${part.repeat}',
        );
        await tap(tester, chooser);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        expect(find.byType(PartSheet), findsNothing);
        expect(scene.paused, isFalse);
        expect(scene.unit, part.repeat - 1);
      }
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(scene.selected, isNull);
      expect(scene.level, Level.core);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'cache miss text scrolls independently of controls on small displays',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final scene = await start(tester);
      await tap(tester, find.text('How It Works'));
      expect(chooser, findsNothing);
      final step = find.text('Step');
      final fixed = tester.getCenter(step);
      final caption = find.text(stages.first.$2);
      final startY = tester.getTopLeft(caption).dy;
      await tester.dragFrom(
        tester.getTopLeft(caption) + const Offset(12, 18),
        const Offset(0, -140),
      );
      await settle(tester);
      expect(tester.getTopLeft(caption).dy, lessThan(startY));
      expect(tester.getCenter(step), fixed);
      await tap(tester, step);
      expect(scene.flow!.step, 1);
      expect(find.text('I/O die').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
