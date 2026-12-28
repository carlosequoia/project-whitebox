part of 'meshes.dart';

/// Illustrative metal routes. A pulse travels a constant distance along
/// all three segments, including the diagonal jog. No path metrics per tick.
class _Track {
  _Track(this.points, this.phase) {
    for (int i = 1; i < 4; i++) {
      lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).distance;
    }
  }

  final List<Offset> points;
  final double phase;
  final lengths = Float64List(4);

  void pulse(Path path, double seconds) {
    final length = lengths[3];
    final head = (seconds * .56 + phase) % 1 * (length + .32);
    final tail = head - math.min(.16, length * .28);
    for (int i = 1; i < 4; i++) {
      final start = lengths[i - 1], end = lengths[i];
      if (head <= start || tail >= end || start == end) continue;
      final a = points[i - 1], b = points[i];
      final dx = b.dx - a.dx, dy = b.dy - a.dy;
      final u = math.max(0.0, (tail - start) / (end - start));
      final v = math.min(1.0, (head - start) / (end - start));
      path
        ..moveTo(a.dx + dx * u, a.dy + dy * u)
        ..lineTo(a.dx + dx * v, a.dy + dy * v);
    }
  }
}

class _Routes {
  final _lines = Path(), _contacts = Path(), _flashes = Path();
  final _tracks = <_Track>[];
  final _metal = Paint()..color = const Color(0xffffdb8d);
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  // Each bundle shares endpoints with the pads on its own physical plane.
  void bundle(Offset start, Offset end, {int count = 5, double pitch = .044}) {
    final horizontal = (end.dx - start.dx).abs() > (end.dy - start.dy).abs();
    final delta = end - start;
    final straight = horizontal
        ? Offset((delta.dx - delta.dx.sign * delta.dy.abs()) / 2, 0)
        : Offset(0, (delta.dy - delta.dy.sign * delta.dx.abs()) / 2);
    for (int i = 0; i < count; i++) {
      final v = (i - (count - 1) / 2) * pitch;
      final shift = horizontal ? Offset(0, v) : Offset(v, 0);
      final a = start + shift, b = end + shift;
      final p = a + straight, q = b - straight;
      _lines
        ..moveTo(a.dx, a.dy)
        ..lineTo(p.dx, p.dy)
        ..lineTo(q.dx, q.dy)
        ..lineTo(b.dx, b.dy);
      _contacts
        ..addRect(Rect.fromCircle(center: a, radius: pitch * .34))
        ..addRect(Rect.fromCircle(center: b, radius: pitch * .34));
      if (i == count ~/ 2) {
        _tracks.add(_Track([a, p, q, b], _tracks.length * .38197));
      }
    }
  }

  void drawMetal(Canvas canvas) {
    if (_tracks.isEmpty) return;
    canvas.drawPath(
      _lines,
      _stroke
        ..strokeWidth = .027
        ..color = const Color(0x98041930),
    );
    canvas.drawPath(
      _lines,
      _stroke
        ..strokeWidth = .013
        ..color = const Color(0xe9dfb16d),
    );
    canvas.drawPath(_contacts, _metal);
  }

  void drawPulses(Canvas canvas, double seconds) {
    if (_tracks.isEmpty) return;
    _flashes.reset();
    for (int i = 0; i < _tracks.length; i++) {
      _tracks[i].pulse(_flashes, seconds);
    }
    canvas.drawPath(
      _flashes,
      _stroke
        ..strokeWidth = .079
        ..color = const Color(0x6600ffdc),
    );
    canvas.drawPath(
      _flashes,
      _stroke
        ..strokeWidth = .035
        ..color = const Color(0xffefffff),
    );
  }
}

/// Reusable masks for dense, schematic die textures. The paths are assembled
/// in world coordinates once, then projected along with their silicon plane.
class _Circuitry {
  final banks = Path(), vias = Path();
  final _rows = Path(), _gates = Path(), _rails = Path(), _cells = Path();
  final _logic = Path(), _copper = Path();
  final routes = _Routes();
  final _fill = Paint();
  final _pen = Paint()..style = PaintingStyle.stroke;

  void layout(Part part, Rect area) {
    if (part.color == gray) return;
    final r = area.deflate(math.min(.033, area.shortestSide * .09));
    final compact = r.shortestSide < .36;
    if (part.inside == Level.core && !compact) {
      // Echo the next level's footprint, including its cache and dispatch band.
      for (final unit in coreParts) {
        final w = r.width / SiliconMesh.boardSize;
        final h = r.height / SiliconMesh.boardSize;
        final rect = Rect.fromCenter(
          center: Offset(r.center.dx + unit.x * w, r.center.dy + unit.z * h),
          width: unit.width * w,
          height: unit.depth * h,
        );
        if (unit.color == teal) {
          _memory(rect, 3, 1);
        } else {
          _tiles(rect, unit.repeat > 1 ? unit.repeat : 2, 1);
        }
      }
      routes.bundle(
        Offset(r.center.dx - .035, r.top + .1),
        Offset(r.center.dx + .035, r.bottom - .1),
        count: 1,
        pitch: .045,
      );
    } else if (part == ioParts[2]) {
      banks.addRect(r);
      final n = compact ? 3 : 9;
      for (int i = 0; i < n; i++) {
        final y = r.top + r.height * (i + .5) / n;
        final line = i.isEven ? _copper : _rails;
        line
          ..moveTo(r.left + .03, y)
          ..lineTo(r.right - .03, y);
      }
      routes.bundle(
        Offset(r.left + .05, r.top + r.height * .33),
        Offset(r.right - .05, r.bottom - r.height * .33),
        count: compact ? 3 : 7,
        pitch: compact ? .029 : .041,
      );
    } else if (part == ioParts[1]) {
      // Parallel transmit and receive lanes.
      banks.addRect(r);
      for (int i = 0; i < 4; i++) {
        final x = r.left + (i + .5) * r.width / 4;
        final a = Offset(x - .04, r.top + .04),
            b = Offset(x + .04, r.bottom - .04);
        routes.bundle(
          i.isEven ? a : b,
          i.isEven ? b : a,
          count: compact ? 3 : 7,
          pitch: compact ? .036 : .041,
        );
      }
    } else if ((part.color == teal && part != ioParts.last) ||
        part == ccdParts.last) {
      _memory(r, math.max(2, (r.width / .33).round()), r.height > .8 ? 2 : 1);
    } else if (part == ioParts.first) {
      _memory(r, compact ? 4 : 6, 2);
      routes.bundle(
        Offset(r.left + .04, r.center.dy),
        Offset(r.right - .04, r.center.dy),
        count: 1,
      );
    } else {
      final gpu = part == ioParts.last;
      final cols = math.max(1, (r.width / (gpu ? .42 : .55)).round());
      final rows = gpu
          ? (compact ? 2 : 3)
          : r.height > .86
          ? 2
          : 1;
      _tiles(r, cols, rows);
      if (r.width > .8) {
        routes.bundle(
          Offset(r.left + .05, r.top + r.height * .42),
          Offset(r.right - .05, r.top + r.height * .58),
          count: 1,
        );
      } else if (r.height > .5) {
        routes.bundle(
          Offset(r.center.dx - .025, r.top + .05),
          Offset(r.center.dx + .025, r.bottom - .05),
          count: 1,
        );
      }
    }
  }

  void _memory(Rect r, int cols, int rows) {
    final w = r.width / cols, h = r.height / rows;
    final lines = math.max(2, (h * 13).round());
    for (int i = 0; i < cols; i++) {
      for (int j = 0; j < rows; j++) {
        final x = r.left + w * i, y = r.top + h * j;
        banks.addRect(Rect.fromLTWH(x, y, w, h).deflate(.007));
        _cells.addRect(Rect.fromLTWH(x + .1 * w, y + .12 * h, .8 * w, .76 * h));
        for (int k = 0; k < lines; k++) {
          final z = y + h * (.14 + .72 * (k + .5) / lines);
          _rows
            ..moveTo(x + .13 * w, z)
            ..lineTo(x + .87 * w, z);
        }
        for (int k = 1; k < 8; k++) {
          final u = x + w * (.1 + .1 * k);
          _gates
            ..moveTo(u, y + .12 * h)
            ..lineTo(u, y + .88 * h);
        }
        _copper
          ..moveTo(x + .1 * w, y + .08 * h)
          ..lineTo(x + .9 * w, y + .08 * h);
        _pad(x + .16 * w, y + .91 * h, w, h);
        _pad(x + .84 * w, y + .91 * h, w, h);
      }
    }
  }

  void _pad(double x, double y, double w, double h) {
    final radius = math.min(.016, math.min(w, h) * .07);
    vias.addRect(Rect.fromLTRB(x - radius, y - radius, x + radius, y + radius));
  }

  void _tiles(Rect r, int cols, int rows) {
    final w = r.width / cols, h = r.height / rows;
    for (int col = 0; col < cols; col++) {
      for (int row = 0; row < rows; row++) {
        final x = r.left + col * w, y = r.top + row * h;
        final flip = (col + row).isOdd;
        banks.addRect(Rect.fromLTWH(x, y, w, h).deflate(.006));
        // Interleaved contacts and short gates sit between two power rails.
        for (int j = 0; j < 3; j++) {
          final z = y + h * (.11 + j * .27);
          final u = x + w * ((j.isEven == flip) ? .12 : .27);
          _cells.addRect(Rect.fromLTWH(u, z, w * .61, h * .21));
          for (int i = 1; i < 7; i++) {
            final a = u + w * i * .087;
            _gates
              ..moveTo(a, z + .02 * h)
              ..lineTo(a, z + .18 * h);
          }
          _logic
            ..moveTo(u, z + .1 * h)
            ..lineTo(u + w * .61, z + .1 * h);
          _pad(u + w * .05, z + .1 * h, w, h);
        }
        for (int i = 0; i < 3; i++) {
          final u = x + w * (.16 + .22 * i);
          final z = y + h * (flip ? .52 - i * .075 : .32 + i * .075);
          final line = i == 1 ? _copper : _rails;
          line
            ..moveTo(u, y + h * .06)
            ..lineTo(u, z)
            ..lineTo(u + .21 * w, z + .15 * h)
            ..lineTo(u + .21 * w, y + .94 * h);
          _pad(u, y + .06 * h, w, h);
          _pad(u + .21 * w, y + .94 * h, w, h);
        }
      }
    }
  }

  void _wire(Canvas c, Path path, Color color, double width) => c.drawPath(
    path,
    _pen
      ..color = color
      ..strokeWidth = width,
  );

  void draw(Canvas c) {
    c.drawPath(banks, _fill..color = const Color(0xbd071d3c));
    c.drawPath(_cells, _fill..color = const Color(0x5a74b4cc));
    _wire(c, _rows, const Color(0xe7b5f5e1), .019);
    _wire(c, _logic, const Color(0xc068cfc7), .014);
    _wire(c, _rails, const Color(0xc9abefff), .016);
    _wire(c, _copper, const Color(0xd5ffb56a), .016);
    _wire(c, _gates, const Color(0x91bdf6f2), .009);
    c.drawPath(vias, _fill..color = const Color(0xffffda8d));
    routes.drawMetal(c);
  }
}
