import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('map shortcuts reject disabled sites and retain the selected CCD and parent zoom', () {
    final scene = ExplorerScene(refined: true)..onGameResize(Vector2(360, 410));
    addTearDown(scene.onDispose);
    expect(() => scene.openSite(1, 3), throwsArgumentError);
    expect(() => scene.openSite(2, 1), throwsArgumentError);
    for (final site in coreSites.where((s) => s.core != null)) {
      scene.openSite(site.ccd, site.site);
      expect(scene.trail, [
        packageParts.first,
        dies[site.ccd],
        ccdParts[site.site],
      ]);
      scene.move(0, 0, 1.5, true);
      scene.back();
      scene.update(1);
      expect(scene.orbit.zoom, closeTo(1.13, .001));
      scene.goTo(0);
      scene.update(1);
      expect(scene.orbit.zoom, closeTo(1, .001));
    }
  });

  testWidgets(
    'Back closes a trace before leaving the inspected core and restores the activity map',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> frames() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pump();
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await frames();
      }

      await tester.pumpWidget(const MyApp());
      await tester.tap(find.text('Live'));
      await frames();
      final view = find.byType(GameWidget<WorkloadGame>);
      final map = tester.state<GameWidgetState<WorkloadGame>>(view).currentGame;
      map.seek(3);
      map.move(13, 5, 1.15, false);
      final zoom = map.orbit.zoom;
      map.selected = coreSites[3];
      map.revision.value++;
      await tester.pump();
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      map.selected = coreSites[8];
      map.revision.value++;
      await tester.pump();
      await tester.tap(find.text('Inspect #7'));
      await frames();
      expect(find.textContaining('From CCD 2'), findsOneWidget);
      await tester.tap(find.text('Trace'));
      await frames();
      expect(find.byTooltip('Close trace'), findsOneWidget);
      await back();
      expect(find.text('Trace'), findsOneWidget);
      await back();
      expect(find.text('Live activity'), findsOneWidget);
      expect(map.orbit.zoom, zoom);
      expect(map.clock.index, 3);
      expect(map.selected, coreSites[8]);
      await back();
      expect(find.text('Live'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
