import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'camera.dart';
import 'data.dart';
import 'meshes.dart';

class _Tag {
  _Tag(this.part)
    : text = TextPainter(
        text: TextSpan(
          text: part.name,
          style: const TextStyle(
            color: Color(0xff194ca7),
            fontFamily: 'JetBrains Mono',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
  final Part part;
  final TextPainter text;
  late final RRect backing = RRect.fromRectAndRadius(
    Rect.fromLTWH(-5, -2, text.width + 10, text.height + 4),
    const Radius.circular(4),
  );
  bool visible = false;
  double left = 0, top = 0;
  double get right => left + text.width;
}

/// Labels occupy disjoint horizontal spans on two rails. The leader stays
/// within its span, and never passes the viewport midline.
class Labels {
  Labels(List<Part> parts) : _tags = parts.map(_Tag.new).toList();
  final List<_Tag> _tags;
  final _point = Float32List(2);
  final _line = Path();
  final _ink = Paint()..color = const Color(0xff3973cf);
  final _paper = Paint()..color = const Color(0xf5ffffff);

  Part? pick(Offset p) {
    for (int i = 0; i < _tags.length; i++) {
      final tag = _tags[i];
      if (tag.visible &&
          p.dx >= tag.left - 6 &&
          p.dx <= tag.right + 6 &&
          (p.dy - tag.top - 7).abs() < 16) {
        return tag.part;
      }
    }
    return null;
  }

  void draw(
    Canvas canvas,
    OrbitCamera camera,
    Mesh mesh,
    double w,
    double h,
    Part? focus,
    int? unit,
  ) {
    for (int i = 0; i < _tags.length; i++) {
      _tags[i].visible = false;
    }
    if (h < 125 || w < 150) return;
    for (int i = 0; i < _tags.length; i++) {
      final tag = _tags[i], p = tag.part;
      if (focus != null && p != focus) continue;
      final y = mesh is! PackageMesh
          ? mesh.surface
          : p == packageParts.first
          ? .48 + mesh.lidLift
          : p == packageParts.last
          ? -.24 + mesh.boardLift
          : p == packageParts[1]
          ? .02 + mesh.boardLift
          : .2 + mesh.dieLift;
      camera.project(
        p == packageParts.first
            ? -.95
            : p.repeat > 1
            ? SiliconMesh.unitX(p, unit ?? (p.repeat - 1) ~/ 2)
            : p.x,
        y,
        p == packageParts.first ? -.78 : p.z,
        _point,
        0,
      );
      final x = _point[0], anchor = _point[1];
      if (x < 9 ||
          x > w - 9 ||
          anchor < 48 ||
          anchor > h - 48 ||
          tag.text.width > w - 32) {
        continue;
      }
      if (mesh.pick(x, anchor) != p.name) continue;
      final high = anchor <= h / 2;
      tag.top = high ? 10 : h - 28;
      tag.left = (x - tag.text.width / 2).clamp(12.0, w - 12 - tag.text.width);
      var clear = true;
      for (int j = 0; j < i; j++) {
        final other = _tags[j];
        if (other.visible &&
            other.top == tag.top &&
            tag.left < other.right + 20 &&
            other.left < tag.right + 20) {
          clear = false;
          break;
        }
      }
      if (!clear) continue;
      tag.visible = true;
      final end = high ? tag.top + 21 : tag.top - 6;
      final cx = tag.left + tag.text.width / 2;
      _line
        ..reset()
        ..moveTo(x, anchor)
        ..lineTo(x, end + (high ? 9 : -9))
        ..lineTo(cx, end)
        ..moveTo(tag.left, end)
        ..lineTo(tag.right, end);
      canvas.drawPath(
        _line,
        _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.save();
      canvas.translate(x, anchor);
      canvas.drawCircle(Offset.zero, 4.5, _paper);
      canvas.drawCircle(Offset.zero, 3, _ink..style = PaintingStyle.fill);
      canvas.translate(tag.left - x, tag.top - anchor);
      // A zoomed die can extend behind the label rail.
      canvas.drawRRect(tag.backing, _paper);
      tag.text.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  void dispose() {
    for (final tag in _tags) {
      tag.text.dispose();
    }
  }
}
