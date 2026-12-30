import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ExplorerScene> start(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    return tester
        .state<GameWidgetState<ExplorerScene>>(
          find.byType(GameWidget<ExplorerScene>),
        )
        .currentGame;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
  }

  testWidgets(
    'Back leaves How It Works immediately after switching from the lighting controls',
    (tester) async {
      final game = await start(tester);
      await tap(tester, find.byTooltip('Studio lighting'));
      expect(find.byTooltip('Close lighting'), findsOneWidget);
      await tap(tester, find.text('How It Works'));
      expect(game.flow, isNotNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(game.flow, isNull);
      expect(find.byTooltip('Studio lighting'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('opening Specs freezes playback until the sheet closes', (
    tester,
  ) async {
    final game = await start(tester);
    await tap(tester, find.text('How It Works'));
    game.togglePlay();
    await tester.pump();
    await tap(tester, find.text('Specs'));
    expect(game.paused, isTrue);
    final before = game.flow!.step;
    await tester.pump(const Duration(seconds: 9));
    expect(game.flow!.step, before);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(game.paused, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
