import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import 'components/falling_item.dart';
import 'components/player.dart';

class MyGame extends FlameGame with HasCollisionDetection {
  static const hud = 'hud';
  static const gameOver = 'gameOver';
  static const space = Color(0xff090e23);
  final score = ValueNotifier(0);
  final level = ValueNotifier(1);
  final _random = Random();
  late final Player _player;
  double _elapsed = 0;
  double _untilSpawn = 0.35;
  int _spawned = 0;
  bool _ended = false;

  @override
  Color backgroundColor() => space;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _player = Player(onHit: _handleHit);
    await add(_player);
  }

  @override
  void update(double dt) {
    if (_ended) return;
    // Avoid skipping through a hitbox after a long frame or app resume.
    final step = min(dt, 1 / 30);
    super.update(step);
    if (_ended) return;
    _elapsed += step;
    level.value = min(10, 1 + _elapsed ~/ 12);
    _untilSpawn -= step;
    if (_untilSpawn <= 0) {
      _spawn();
      _untilSpawn += 0.95 - (level.value - 1) * 0.055;
    }
  }

  void _spawn() {
    // A predictable first pair teaches the rules before random play starts.
    final orb = _spawned == 0 || (_spawned >= 2 && _random.nextDouble() < 0.4);
    final x = _spawned < 2
        ? size.x / 2
        : 22 + _random.nextDouble() * (size.x - 44);
    _spawned++;
    add(
      FallingItem(
        kind: orb ? ItemKind.orb : ItemKind.hazard,
        speed: min(640.0, size.y * (0.36 + 0.035 * (level.value - 1))),
        x: x,
      ),
    );
  }

  void _handleHit(ItemKind kind) {
    if (_ended) return;
    if (kind == ItemKind.orb) {
      score.value += 10;
      return;
    }
    _ended = true;
    _player.enabled = false;
    pauseEngine();
    overlays.remove(hud);
    overlays.add(gameOver);
  }

  void restart() {
    if (!_ended) return;
    removeAll(children.whereType<FallingItem>().toList());
    _player.reset();
    _elapsed = 0;
    _untilSpawn = 0.35;
    _spawned = 0;
    score.value = 0;
    level.value = 1;
    _ended = false;
    overlays.remove(gameOver);
    overlays.add(hud);
    resumeEngine();
  }

  final _starPaint = Paint()..color = const Color(0x7799b7fa);

  @override
  void render(Canvas canvas) {
    for (var i = 1; i <= 75; i++) {
      final x = (i * 0.618 % 1) * size.x;
      final y = (i * i * 7.37 + _elapsed * (8 + i % 3 * 9)) % size.y;
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.4 : 0.7, _starPaint);
    }
    super.render(canvas);
  }

  @override
  void onDispose() {
    score.dispose();
    level.dispose();
    super.onDispose();
  }
}
