import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/game/components/falling_item.dart';
import 'package:game1_betabuild/game/components/player.dart';
import 'package:game1_betabuild/game/my_game.dart';
import 'package:game1_betabuild/overlays/hud_overlay.dart';
import 'package:game1_betabuild/overlays/game_over_overlay.dart';

void main() {
  testWidgets('Catch, crash, restart and drag within the screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameWidget<MyGame>.controlled(
            gameFactory: MyGame.new,
            initialActiveOverlays: const [MyGame.hud],
            overlayBuilderMap: {
              MyGame.hud: (_, game) => HudOverlay(game: game),
              MyGame.gameOver: (_, game) => GameOverOverlay(game: game),
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final game = tester
        .state<GameWidgetState<MyGame>>(find.byType(GameWidget<MyGame>))
        .currentGame;
    for (var frame = 0; frame < 185; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('10'), findsOneWidget);
    for (var frame = 0; frame < 70; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Game over'), findsOneWidget);
    expect(game.paused, isTrue);
    await tester.tap(find.text('Restart'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.paused, isFalse);
    expect(find.text('0'), findsOneWidget);
    expect(game.children.whereType<FallingItem>(), isEmpty);
    final player = game.children.whereType<Player>().single;
    expect(player.x, 195);
    await tester.dragFrom(const Offset(50, 400), const Offset(320, 0));
    await tester.pump();
    expect(player.x, 390 - player.width / 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
