import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

class OrbitViewport<T extends Game> extends StatefulWidget {
  const OrbitViewport({
    super.key,
    required this.game,
    required this.onMove,
    required this.onTap,
    this.onTouch,
  });
  final T game;
  final void Function(double, double, double, bool) onMove;
  final ValueChanged<Offset> onTap;
  final ValueChanged<int>? onTouch;

  @override
  State<OrbitViewport<T>> createState() => _OrbitViewportState<T>();
}

class _OrbitViewportState<T extends Game> extends State<OrbitViewport<T>> {
  double lastScale = 1;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => widget.onTouch?.call(1),
    onPointerUp: (_) => widget.onTouch?.call(-1),
    onPointerCancel: (_) => widget.onTouch?.call(-1),
    onPointerSignal: (e) {
      if (e is PointerScrollEvent) {
        widget.onMove(0, 0, exp(-e.scrollDelta.dy * .0015), true);
      }
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => widget.onTap(d.localPosition),
      onScaleStart: (_) => lastScale = 1,
      onScaleUpdate: (d) {
        widget.onMove(
          d.focalPointDelta.dx,
          d.focalPointDelta.dy,
          lastScale > 0 ? d.scale / lastScale : 1,
          d.pointerCount > 1,
        );
        lastScale = d.scale;
      },
      child: ClipRect(child: GameWidget(game: widget.game)),
    ),
  );
}
