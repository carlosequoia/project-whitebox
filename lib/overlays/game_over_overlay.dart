import 'package:material_ui/material_ui.dart';

import '../game/my_game.dart';

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.game});

  final MyGame game;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xbb060919),
      child: Center(
        child: Card(
          color: const Color(0xff18203e),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'ORBIT DROP',
                  style: TextStyle(
                    color: Color(0xff52f4da),
                    letterSpacing: 3,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Game over',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  'Score ${game.score.value}   •   Level ${game.level.value}',
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xffffd45c),
                  ),
                ),
                const SizedBox(height: 26),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff52f4da),
                    foregroundColor: MyGame.space,
                    minimumSize: const Size(190, 52),
                  ),
                  onPressed: game.restart,
                  icon: const Icon(Icons.replay),
                  label: const Text('Restart'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
