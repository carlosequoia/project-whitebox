import 'package:material_ui/material_ui.dart';

import '../game/my_game.dart';

class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});

  final MyGame game;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _counter('SCORE', game.score, const Color(0xffffd45c)),
                _counter('LEVEL', game.level, const Color(0xff52f4da)),
              ],
            ),
            const Spacer(),
            const FittedBox(
              child: Text(
                '↔  Drag to move   •   Catch gold   •   Dodge red',
                style: TextStyle(
                  color: Color(0xffc1cbea),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counter(String label, ValueNotifier<int> value, Color color) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xe518203e),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xff303c62)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            ValueListenableBuilder<int>(
              valueListenable: value,
              builder: (_, number, _) => Text(
                '$number',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
