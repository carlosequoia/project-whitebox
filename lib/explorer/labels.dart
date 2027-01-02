import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'camera.dart';
import 'data.dart';
import 'meshes.dart';

class _Caption {
  _Caption(String title)
    : text = TextPainter(
        text: TextSpan(
          text: title,
          style: const TextStyle(
            color: Color(0xff194ca7),
            fontFamily: 'JetBrains Mono',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
  final TextPainter text;
  late final RRect backing = RRect.fromRectAndRadius(
    Rect.fromLTWH(-5, -2, text.width + 10, text.height + 4),
    const Radius.circular(4),
  );
  void dispose() => text.dispose();
}

class _Tag {
  _Tag(this.part)
    : normal = _Caption(part.name),
      expanded = _description(part),
      units = [
        for (int i = 0; part.repeat > 1 && i < part.repeat; i++)
          _Caption(part.unitName(i)),
      ];
  final Part part;
  final _Caption normal;
  final _Caption? expanded;
  final List<_Caption> units;
  late _Caption current;
  TextPainter get text => current.text;

  static _Caption? _description(Part p) {
    if (p.inside == Level.ccd) {
      final enabled = ccdParts.where((s) => s.inside == Level.core).length;
      return _Caption('${p.name} · $enabled cores');
    }
    if (p.inside == Level.core) return _Caption('${p.name} · Zen 5');
    if (p.color == gray) return _Caption('${p.name} · Disabled');
    if (p == ccdParts.last) return _Caption('${p.name} · Shared');
    if (p == dies.last) return _Caption('${p.name} · Connectivity');
    if (p == coreParts.last) return _Caption('${p.name} · Private');
    return null;
  }

  void dispose() {
    normal.dispose();
    expanded?.dispose();
    for (final caption in units) {
      caption.dispose();
    }
  }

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
      tag.current = unit != null && p.repeat > 1
          ? tag.units[unit]
          : camera.zoom >= 1.4
          ? tag.expanded ?? tag.normal
          : tag.normal;
      final y = mesh is! PackageMesh
          ? mesh.surface
          : p == packageParts.first
          ? .48 + mesh.lidLift
          : p == packageParts.last
          ? -.24 + mesh.boardLift
          : p == packageParts[1]
          ? .02 + mesh.boardLift
          : .2 + mesh.dieLift;
      final scale = mesh is PackageMesh && dies.contains(p)
          ? mesh.dieScale
          : 1.0;
      final contact = mesh is PackageMesh && p == packageParts.last
          ? mesh.contactAnchor
          : null;
      camera.project(
        p == packageParts.first
            ? -.95
            : p.repeat > 1
            ? SiliconMesh.unitX(p, unit ?? (p.repeat - 1) ~/ 2)
            : contact ?? p.x * scale,
        y,
        p == packageParts.first ? -.78 : contact ?? p.z * scale,
        _point,
        0,
      );
      var x = _point[0], anchor = _point[1];
      if (camera.zoom >= 1.4 && mesh is SiliconMesh) {
        // Panning may leave the middle of a long cache bank off screen.
        // A clamped anchor still has to hit the same visible part below.
        x = x.clamp(12.0, w - 12);
        anchor = anchor.clamp(48.0, h - 48);
      }
      if (tag.text.width > w - 32) tag.current = tag.normal;
      if (x < 9 ||
          x > w - 9 ||
          anchor < 48 ||
          anchor > h - 48 ||
          tag.text.width > w - 32) {
        continue;
      }
      if (focus != null &&
          unit != null &&
          (x != _point[0] || anchor != _point[1])) {
        continue;
      }
      if (mesh.pick(x, anchor) != p.name) continue;
      // Keep a centered label on one rail through the idle bob.
      final high = (anchor - h / 2).abs() < 10
          ? tag.top <= 10
          : anchor <= h / 2;
      tag.top = high ? 10 : h - 28;
      // Reserve each leader's vertical span. Slide adjacent captions
      // toward free space, falling back to the short name on a busy rail.
      var left = 12.0, right = w - 12;
      for (int j = 0; j < i; j++) {
        final other = _tags[j];
        if (!other.visible || other.top != tag.top) continue;
        if (x < other.left) {
          right = math.min(right, other.left - 14);
        } else {
          left = math.max(left, other.right + 14);
        }
      }
      if (x < left - 3 || x > right + 3) continue;
      if (right - left < tag.text.width) tag.current = tag.normal;
      if (right - left < tag.text.width) continue;
      tag.left = (x - tag.text.width / 2).clamp(left, right - tag.text.width);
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
      canvas.drawRRect(tag.current.backing, _paper);
      tag.text.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  void dispose() {
    for (final tag in _tags) {
      tag.dispose();
    }
  }
}
