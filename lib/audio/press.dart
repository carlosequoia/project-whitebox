import 'package:material_ui/material_ui.dart';

import 'sound.dart';

/// Keep the existing invisible splash. Confirm runs only when a tap wins
/// the gesture arena, so a drag across a scrollable card stays quiet.
class PressFeedback extends InteractiveInkFeatureFactory {
  const PressFeedback();
  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) => _Press(
    controller: controller,
    referenceBox: referenceBox,
    color: color,
    onRemoved: onRemoved,
  );
}

class _Press extends NoSplash {
  _Press({
    required super.controller,
    required super.referenceBox,
    required super.color,
    super.onRemoved,
  });
  @override
  void confirm() {
    sound.confirmed();
    super.confirm();
  }
}
