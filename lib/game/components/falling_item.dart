import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

enum ItemKind { orb, hazard }

class FallingItem extends PositionComponent with CollisionCallbacks {
  FallingItem({required this.kind, required this.speed, required double x})
    : super(
        position: Vector2(x, -20),
        size: Vector2.all(kind == ItemKind.orb ? 28 : 36),
        anchor: Anchor.center,
      );

  final ItemKind kind;
  final double speed;
  late double _bottom;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(CircleHitbox(collisionType: CollisionType.passive));
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _bottom = size.y;
    if (size.x >= width) x = x.clamp(width / 2, size.x - width / 2);
  }

  @override
  void update(double dt) {
    super.update(dt);
    y += speed * dt;
    if (y - height / 2 > _bottom) removeFromParent();
  }

  // A sprite can replace this drawing while keeping the circular hitbox.
  @override
  void render(Canvas canvas) {
    final r = width / 2;
    final center = Offset(r, r);
    final orb = kind == ItemKind.orb;
    final color = orb ? const Color(0xffffd45c) : const Color(0xffff566d);
    final paint = Paint()..color = color.withAlpha(32);
    canvas.drawCircle(center, r + 5, paint);
    canvas.drawCircle(center, r, paint..color = color);
    canvas.drawCircle(
      center,
      r - 3,
      paint..color = orb ? const Color(0xffae540a) : const Color(0xff751a40),
    );
    if (orb) {
      final gem = Path()
        ..moveTo(r, 6)
        ..lineTo(r + 5, r)
        ..lineTo(r, r + 8)
        ..lineTo(r - 5, r)
        ..close();
      canvas.drawPath(gem, paint..color = const Color(0xfffff2a9));
    } else {
      paint
        ..color = const Color(0xffffb4b9)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(12, 12), const Offset(24, 24), paint);
      canvas.drawLine(const Offset(24, 12), const Offset(12, 24), paint);
    }
  }
}
