import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

class OrbitViewport<T extends Game> extends StatefulWidget {
  const OrbitViewport({
    super.key,
    required this.game,
    required this.onMove,
    required this.onTap,
    this.onTouch,
    this.label = '3D processor',
    this.onReset,
  });
  final T game;
  final void Function(double, double, double, bool) onMove;
  final ValueChanged<Offset> onTap;
  final ValueChanged<int>? onTouch;
  final String label;
  final VoidCallback? onReset;

  @override
  State<OrbitViewport<T>> createState() => _OrbitViewportState<T>();
}

class _OrbitViewportState<T extends Game> extends State<OrbitViewport<T>> {
  double lastScale = 1;
  final focus = FocusNode(debugLabel: '3D camera');
  bool highlight = false;

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  void _orbit(double dx, double dy) => widget.onMove(dx, dy, 1, false);
  void _zoom(double factor) => widget.onMove(0, 0, factor, true);
  void _pan(double dx, double dy) => widget.onMove(dx, dy, 1, true);

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _orbit(-18, 0),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () => _orbit(18, 0),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _orbit(0, -12),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => _orbit(0, 12),
      const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): () =>
          _pan(-20, 0),
      const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): () =>
          _pan(20, 0),
      const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): () =>
          _pan(0, -20),
      const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true): () =>
          _pan(0, 20),
      const SingleActivator(LogicalKeyboardKey.equal): () => _zoom(1.16),
      const SingleActivator(LogicalKeyboardKey.equal, shift: true): () =>
          _zoom(1.16),
      const SingleActivator(LogicalKeyboardKey.minus): () => _zoom(1 / 1.16),
      if (widget.onReset != null)
        const SingleActivator(LogicalKeyboardKey.home): widget.onReset!,
    },
    child: FocusableActionDetector(
      focusNode: focus,
      onShowFocusHighlight: (value) => setState(() => highlight = value),
      child: Semantics(
        container: true,
        label: widget.label,
        hint: 'Arrow keys rotate. Shift and arrows pan. Plus and minus zoom.',
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Rotate left'): () =>
              _orbit(-18, 0),
          const CustomSemanticsAction(label: 'Rotate right'): () =>
              _orbit(18, 0),
          const CustomSemanticsAction(label: 'Tilt up'): () => _orbit(0, -12),
          const CustomSemanticsAction(label: 'Tilt down'): () => _orbit(0, 12),
          const CustomSemanticsAction(label: 'Zoom in'): () => _zoom(1.16),
          const CustomSemanticsAction(label: 'Zoom out'): () => _zoom(1 / 1.16),
          if (widget.onReset != null)
            const CustomSemanticsAction(label: 'Reset camera'): widget.onReset!,
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: highlight
                ? Border.all(color: const Color(0xff165be3), width: 2)
                : null,
          ),
          child: Listener(
            onPointerDown: (_) {
              focus.requestFocus();
              widget.onTouch?.call(1);
            },
            onPointerUp: (_) => widget.onTouch?.call(-1),
            onPointerCancel: (_) => widget.onTouch?.call(-1),
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) {
                widget.onMove(0, 0, exp(-e.scrollDelta.dy * .0015), true);
              }
            },
            child: GestureDetector(
              excludeFromSemantics: true,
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
          ),
        ),
      ),
    ),
  );
}
