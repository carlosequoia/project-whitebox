import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';

import 'falling_item.dart';

class Player extends PositionComponent with DragCallbacks, CollisionCallbacks {
  Player({required this.onHit})
    : super(size: Vector2(60, 32), anchor: Anchor.center, priority: 1);

  final void Function(ItemKind) onHit;
  bool enabled = true;
  double _screenWidth = 0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(RectangleHitbox(position: Vector2(4, 6), size: Vector2(52, 23)));
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    final fraction = _screenWidth > 0 ? x / _screenWidth : 0.5;
    _screenWidth = size.x;
    _moveTo(size.x * fraction);
    y = size.y - (size.y * 0.14).clamp(60.0, 110.0);
  }

  void reset() {
    enabled = true;
    x = _screenWidth / 2;
  }

  void _moveTo(double target) {
    x = _screenWidth <= width
        ? _screenWidth / 2
        : target.clamp(width / 2, _screenWidth - width / 2);
  }

  // Drag anywhere. Only the ship's RectangleHitbox participates in collisions.
  @override
  bool containsLocalPoint(Vector2 point) => enabled;

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (enabled) _moveTo(x + event.canvasDelta.x);
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (enabled && other is FallingItem && !other.isRemoving) {
      other.removeFromParent();
      onHit(other.kind);
    }
  }

  // Replace this hull with a SpriteComponent child when art is ready.
  static final _hull = Path()
    ..moveTo(0, 18)
    ..lineTo(5, 5)
    ..lineTo(17, 16)
    ..lineTo(30, 0)
    ..lineTo(43, 16)
    ..lineTo(55, 5)
    ..lineTo(60, 18)
    ..lineTo(48, 30)
    ..lineTo(12, 30)
    ..close();

  @override
  void render(Canvas canvas) {
    final paint = Paint()..color = const Color(0x443af5dc);
    canvas.drawOval(const Rect.fromLTWH(3, 20, 54, 19), paint);
    canvas.drawPath(_hull, paint..color = const Color(0xff52f4da));
    canvas.drawCircle(
      const Offset(30, 16),
      7,
      paint..color = const Color(0xff155173),
    );
    canvas.drawCircle(
      const Offset(30, 15),
      4,
      paint..color = const Color(0xffdffffb),
    );
    canvas.drawRect(const Rect.fromLTWH(17, 28, 26, 4), paint);
  }
}
