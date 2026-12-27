import 'dart:typed_data';
import 'dart:ui';

import 'dart:math' as math;

import 'camera.dart';
import 'data.dart';

part 'package_mesh.dart';

class _Solid {
  _Solid(this.id, this.x, this.y, this.z, this.layer, this.start, this.end);
  final String id;
  final double x, y, z;
  final int layer, start, end;
  double depth = 0;
}

/// Solids in each horizontal layer have disjoint footprints. Decorations
/// occupy separate planes so a large face never sorts through its details.
class Mesh {
  double elevation = 0;
  final _parts = <_Solid>[];
  final _points = <double>[];
  final _tints = <int>[];
  late final Float32List world, screen;
  late final Int32List colors;
  late final Uint16List indices;
  final _face = Path();
  final _paint = Paint()
    ..isAntiAlias = true
    ..strokeJoin = StrokeJoin.round;
  late final List<Color> _palette;
  int _used = 0;
  late final List<String> _owners;

  void _quad(String owner, List<double> xyz, int color, int layer) {
    final start = _points.length ~/ 3;
    _points.addAll(xyz);
    _tints.add(color | 0xff000000);
    _parts.add(
      _Solid(
        owner,
        (xyz[0] + xyz[6]) / 2,
        (xyz[1] + xyz[7]) / 2,
        (xyz[2] + xyz[8]) / 2,
        layer,
        start,
        start + 4,
      ),
    );
  }

  void box(
    String id,
    double x,
    double y,
    double z,
    double w,
    double h,
    double d,
    int color,
    int layer,
  ) {
    final left = x - w / 2,
        right = x + w / 2,
        back = z - d / 2,
        front = z + d / 2,
        top = y + h / 2,
        base = y - h / 2;
    final start = _points.length ~/ 3;
    void face(List<double> coords, double light) {
      _points.addAll(coords);
      final r = ((color >> 16 & 255) * light).round();
      final g = ((color >> 8 & 255) * light).round();
      final b = ((color & 255) * light).round();
      _tints.add(0xff000000 | r << 16 | g << 8 | b);
    }

    face([
      left,
      top,
      back,
      right,
      top,
      back,
      right,
      top,
      front,
      left,
      top,
      front,
    ], 1);
    if (h > 0) {
      face([
        left,
        base,
        front,
        right,
        base,
        front,
        right,
        base,
        back,
        left,
        base,
        back,
      ], .84);
      face([
        left,
        top,
        front,
        right,
        top,
        front,
        right,
        base,
        front,
        left,
        base,
        front,
      ], .65);
      face([
        right,
        top,
        back,
        left,
        top,
        back,
        left,
        base,
        back,
        right,
        base,
        back,
      ], .58);
      face([
        left,
        top,
        back,
        left,
        top,
        front,
        left,
        base,
        front,
        left,
        base,
        back,
      ], .81);
      face([
        right,
        top,
        front,
        right,
        top,
        back,
        right,
        base,
        back,
        right,
        base,
        front,
      ], .72);
    }
    _parts.add(_Solid(id, x, y, z, layer, start, _points.length ~/ 3));
  }

  void seal() {
    world = Float32List.fromList(_points);
    final n = world.length ~/ 3;
    assert(n < 65536);
    screen = Float32List(2 * n);
    colors = Int32List.fromList(_tints);
    indices = Uint16List(n ~/ 4);
    _owners = List.filled(n ~/ 4, '');
    for (final part in _parts) {
      for (var i = part.start; i < part.end; i += 4) {
        _owners[i ~/ 4] = part.id;
      }
    }
    _palette = colors.map<Color>(Color.new).toList();
    _points.clear();
    _tints.clear();
  }

  double _cross(int i, int j, double x, double y) {
    final a = i * 2, b = j * 2;
    return (screen[b] - screen[a]) * (y - screen[a + 1]) -
        (screen[b + 1] - screen[a + 1]) * (x - screen[a]);
  }

  String? pick(double x, double y) {
    for (int k = _used - 1; k >= 0; k--) {
      final i = indices[k];
      if (_cross(i, i + 1, x, y) >= 0 &&
          _cross(i + 1, i + 2, x, y) >= 0 &&
          _cross(i + 2, i + 3, x, y) >= 0 &&
          _cross(i + 3, i, x, y) >= 0) {
        return _owners[i ~/ 4];
      }
    }
    return null;
  }

  // Each block grows about its own center, keeping its picking faces in sync.
  late final Float32List _rest;
  void savePose() {
    _rest = Float32List.fromList(world);
  }

  void scalePart(String id, double factor) {
    for (int j = 0; j < _parts.length; j++) {
      final p = _parts[j];
      if (p.id != id) continue;
      for (int k = 3 * p.start; k < 3 * p.end; k += 3) {
        world[k] = p.x + (_rest[k] - p.x) * factor;
        world[k + 2] = p.z + (_rest[k + 2] - p.z) * factor;
      }
    }
  }

  void draw(Canvas canvas, OrbitCamera camera) {
    // Insertion sort keeps the previous frame's nearly sorted order.
    for (var i = 0; i < _parts.length; i++) {
      final p = _parts[i];
      p.depth = camera.depth(p.x, p.y + elevation, p.z);
      var j = i;
      while (j > 0) {
        final q = _parts[j - 1];
        if (p.layer == q.layer
            ? p.depth <= q.depth
            : (camera.eyeHeight >= 0 ? p.layer > q.layer : p.layer < q.layer)) {
          break;
        }
        _parts[j] = q;
        j--;
      }
      _parts[j] = p;
    }
    for (int i = 0, j = 0; i < world.length; i += 3, j += 2) {
      camera.project(
        world[i],
        world[i + 1] + elevation,
        world[i + 2],
        screen,
        j,
      );
    }
    var k = 0;
    for (int s = 0; s < _parts.length; s++) {
      final part = _parts[s];
      for (int i = part.start; i < part.end; i += 4) {
        if (_cross(i, i + 1, screen[2 * i + 4], screen[2 * i + 5]) <= 0) {
          continue;
        }
        indices[k++] = i;
      }
    }
    _used = k;
    // Rasterize each complete face with one antialiased contour. A subpixel
    // rim seals shared solid edges without stroking a triangle diagonal.
    for (int j = 0; j < k; j++) {
      final i = indices[j], a = i * 2;
      _face
        ..reset()
        ..moveTo(screen[a], screen[a + 1])
        ..lineTo(screen[a + 2], screen[a + 3])
        ..lineTo(screen[a + 4], screen[a + 5])
        ..lineTo(screen[a + 6], screen[a + 7])
        ..close();
      _paint
        ..color = _palette[i ~/ 4]
        ..style = PaintingStyle.fill;
      canvas.drawPath(_face, _paint);
      if (world[i * 3 + 1] != world[(i + 2) * 3 + 1]) {
        canvas.drawPath(
          _face,
          _paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = .65,
        );
      }
    }
  }
}

PackageMesh packageMesh() => PackageMesh();

Mesh modelFor(Level level, {bool includeBoard = true}) {
  if (level == Level.package) return packageMesh();
  final m = Mesh();
  if (includeBoard) {
    m.box(
      '',
      0,
      -.14,
      0,
      4.5,
      .25,
      4.5,
      level == Level.dies ? 0x218e7e : 0x23395a,
      0,
    );
  }
  for (final p in partsFor(level)) {
    final pitch = p.width / p.repeat;
    for (int i = 0; i < p.repeat; i++) {
      final x = p.x - p.width / 2 + pitch * (i + .5);
      final w = pitch - (p.repeat == 1 ? 0 : .045);
      m.box(p.name, x, .095, p.z, w, .18, p.depth, p.color, 1);
      // Separate die passivation and metal routing planes.
      m.box(p.name, x, .189, p.z, w * .91, 0, p.depth * .90, 0x243754, 2);
      final columns = w > .75 ? 4 : 1;
      for (int j = 0; j < columns; j++) {
        final cx = x + w * .88 * ((j + .5) / columns - .5);
        m.box(
          p.name,
          cx,
          .193,
          p.z,
          w * .81 / columns,
          0,
          p.depth * .84,
          p.color,
          3,
        );
        if (p.color != gray) {
          // Fine bus bars and bond pads, in the gaps between routing bands.
          if (w > .7 && p.depth > .6) {
            for (final side in [-1, 1]) {
              m.box(
                p.name,
                cx,
                .196,
                p.z + side * p.depth * .33,
                w * .63 / columns,
                0,
                .025,
                0xa3bfda,
                4,
              );
              for (int pad = 0; pad < 3; pad++) {
                m.box(
                  p.name,
                  cx + (pad - 1) * w * .21 / columns,
                  .196,
                  p.z + side * p.depth * .26,
                  .032,
                  0,
                  .035,
                  0xffda91,
                  4,
                );
              }
            }
          }
          for (int k = 0; k < 3; k++) {
            m.box(
              p.name,
              cx,
              .196,
              p.z + p.depth * (.19 + k * .075),
              w * .60 / columns,
              0,
              .012,
              0xe3edfe,
              4,
            );
          }
        }
      }
    }
  }
  m.seal();
  return m;
}
