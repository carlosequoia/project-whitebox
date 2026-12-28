part of 'meshes.dart';

/// The patterned interconnect, silicon and base separate along the local Y
/// axis. All footprints use the same part coordinates, including hit tests.
class SiliconMesh extends Mesh {
  static const boardSize = 4.5;
  SiliconMesh(this.level, this.hasBoard, {this.patterned = true}) {
    if (hasBoard) {
      _base.box(
        '',
        0,
        -.14,
        0,
        boardSize,
        .25,
        boardSize,
        level == Level.dies ? 0x197568 : 0x192f49,
        0,
      );
      for (int side = 0; side < 4; side++) {
        for (int i = -13; i <= 13; i++) {
          final v = i * .155;
          _pads.addRect(
            Rect.fromLTWH(
              side.isEven
                  ? v
                  : side == 1
                  ? -2.16
                  : 2.13,
              side.isOdd
                  ? v
                  : side == 0
                  ? -2.16
                  : 2.13,
              .038,
              .038,
            ),
          );
        }
      }
      _base.seal();
    }
    for (final part in partsFor(level)) {
      final pitch = part.width / part.repeat;
      for (int i = 0; i < part.repeat; i++) {
        final x = unitX(part, i), z = part.z;
        final w = pitch - (part.repeat == 1 ? 0 : .045), d = part.depth;
        final r = Rect.fromLTWH(x - w / 2, z - d / 2, w, d);
        _body.box(part.name, x, .068, z, w, .136, d, 0x405571, 0);
        _body.box(part.name, x, .137, z, w - .04, 0, d - .04, part.color, 1);
        box(part.name, x, .167, z, w, .054, d, part.color, 0);
        _finish.addRect(r);
        _edges
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left, r.top)
          ..lineTo(r.right, r.top);
        _feet.addRect(r.deflate(.025));
        if (!patterned) continue;
        if (level == Level.dies) {
          _preview(part, r);
        } else {
          _patterns(part, r);
        }
      }
    }
    _body.seal();
    seal();
  }

  final Level level;
  final bool hasBoard, patterned;
  final _base = Mesh(), _body = Mesh();
  final _pads = Path(), _feet = Path(), _edges = Path(), _finish = Path();
  final _lanes = Path(), _traces = Path(), _banks = Path(), _vias = Path();
  final _paintFlat = Paint();
  final _pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final _reflection = Paint()
    ..shader = Gradient.linear(
      const Offset(-1.9, -1.2),
      const Offset(1.9, 1.2),
      const [
        Color(0x22152745),
        Color(0x08e3f9ff),
        Color(0x55edffff),
        Color(0x04dbefff),
        Color(0x30102345),
      ],
      const [0, .38, .5, .62, 1],
    );
  double _spread = 0;
  @override
  set spread(double value) => _spread = value;
  @override
  double get surface => elevation + .194 + 1.52 * _spread;

  static double unitX(Part part, int index) =>
      part.x + part.width * ((index + .5) / part.repeat - .5);

  // Use an actual hit face, even on the side of a lifted block.
  int unitAt(Part part, Offset point) {
    final upper = _pickFace(point.dx, point.dy);
    final lower = _body._pickFace(point.dx, point.dy);
    final hitBody = upper < 0 || (_below && lower >= 0);
    final x = hitBody ? _body.world[3 * lower] : world[3 * upper];
    return (((x - part.x) / part.width + .5) * part.repeat).floor().clamp(
      0,
      part.repeat - 1,
    );
  }

  final _focus = Path();
  void focus(Part? part, int? unit) {
    _focus.reset();
    if (part == null) return;
    final x = unit == null ? part.x : unitX(part, unit);
    final w = unit == null ? part.width : part.width / part.repeat - .045;
    _focus.addRect(
      Rect.fromLTWH(
        x - w / 2,
        part.z - part.depth / 2,
        w,
        part.depth,
      ).deflate(.018),
    );
  }

  // Preview the next level without changing the pickable die footprint.
  final _inlays = <Color, Path>{};
  late final _inks = _inlays.keys.toList(growable: false);
  void _preview(Part die, Rect r) {
    final sx = r.width / boardSize, sz = r.height / boardSize;
    for (final block in partsFor(die.inside!)) {
      final area = Rect.fromCenter(
        center: Offset(die.x + block.x * sx, die.z + block.z * sz),
        width: block.width * sx,
        height: block.depth * sz,
      );
      _inlays
          .putIfAbsent(Color(0xff000000 | block.color), Path.new)
          .addRect(area);
      _patterns(block, area);
    }
  }

  // Repeated memory banks use dense word lines. Logic uses staggered signal
  // routes with a contact at each end. All paths are built once per level.
  void _patterns(Part part, Rect r) {
    if (part.color == gray) return;
    final cache =
        part.name.contains('L1') ||
        part.name.contains('L2') ||
        part.name.contains('L3') ||
        part.name == 'Op cache';
    final cols = math.max(1, (r.width / (cache ? .31 : .47)).round());
    final rows = math.max(1, (r.height / (cache ? .42 : .66)).round());
    final w = (r.width - .065) / cols, h = (r.height - .065) / rows;
    for (int col = 0; col < cols; col++) {
      for (int row = 0; row < rows; row++) {
        final x = r.left + .0325 + col * w, z = r.top + .0325 + row * h;
        _banks.addRect(Rect.fromLTWH(x + .009, z + .009, w - .018, h - .018));
        if (cache) {
          for (int n = 1; n <= 6; n++) {
            final y = z + h * n / 7;
            _lanes
              ..moveTo(x + .04, y)
              ..lineTo(x + w - .04, y);
          }
        } else {
          for (int n = 0; n < 4; n++) {
            final u = x + w * (.15 + n * .16), v = z + h * (.32 + .09 * n);
            _traces
              ..moveTo(u, z + h * .15)
              ..lineTo(u, v)
              ..lineTo(u + w * .2, v + h * .13)
              ..lineTo(u + w * .2, z + h * .85);
          }
        }
        for (final f in [.18, .82]) {
          _vias.addRect(Rect.fromLTWH(x + w * f - .015, z + .025, .03, .028));
          _vias.addRect(
            Rect.fromLTWH(x + w * f - .015, z + h - .053, .03, .028),
          );
        }
      }
    }
  }

  void _wire(Canvas canvas, Path path, Color color, double width) {
    canvas.drawPath(
      path,
      _pen
        ..color = color
        ..strokeWidth = width,
    );
  }

  void _drawBase(Canvas canvas, OrbitCamera camera) {
    if (!hasBoard) return;
    _base.elevation = elevation - _spread * 1.52;
    _base.draw(canvas, camera);
    final top = _base.elevation - .015;
    if (camera.eyeHeight <= top) return;
    canvas.save();
    camera.onPlane(canvas, top);
    canvas.drawPath(_feet, _paintFlat..color = const Color(0xff0c2032));
    canvas.drawPath(_pads, _paintFlat..color = const Color(0xffdfbc75));
    if (_spread > 0) {
      canvas.drawPath(_vias, _paintFlat..color = const Color(0xffd6ae67));
    }
    canvas.restore();
  }

  void _drawBody(Canvas canvas, OrbitCamera camera) {
    _body.elevation = elevation;
    _body.draw(canvas, camera);
    if (_spread == 0 || camera.eyeHeight <= elevation + .137) return;
    canvas.save();
    camera.onPlane(canvas, elevation + .137);
    canvas.drawPath(_banks, _paintFlat..color = const Color(0x990b2443));
    canvas.drawPath(_vias, _paintFlat..color = const Color(0xffffce79));
    canvas.restore();
  }

  void _drawRouting(Canvas canvas, OrbitCamera camera) {
    final rest = elevation;
    elevation = rest + _spread * 1.52;
    super.draw(canvas, camera);
    elevation = rest;
    if (!patterned || camera.eyeHeight <= surface) return;
    canvas.save();
    camera.onPlane(canvas, surface);
    if (_inlays.isNotEmpty) {
      canvas.drawPath(_finish, _paintFlat..color = const Color(0xff1e3956));
      for (int i = 0; i < _inks.length; i++) {
        final color = _inks[i];
        canvas.drawPath(_inlays[color]!, _paintFlat..color = color);
      }
    }
    canvas.drawPath(_banks, _paintFlat..color = const Color(0x8c0b2443));
    _wire(canvas, _lanes, const Color(0xbbceffef), .018);
    _wire(canvas, _traces, const Color(0xb0a6e8ff), .018);
    canvas.drawPath(_vias, _paintFlat..color = const Color(0xffffdf98));
    _wire(canvas, _edges, const Color(0xb8efffff), .014);
    canvas.save();
    canvas.clipPath(_finish, doAntiAlias: false);
    canvas.translate(1.6 * math.sin(camera.yaw), .6 * math.cos(camera.pitch));
    canvas.drawRect(const Rect.fromLTRB(-5, -5, 5, 5), _reflection);
    canvas.restore();
    _wire(canvas, _focus, const Color(0xffffffff), .032);
    canvas.restore();
  }

  bool _below = false;
  @override
  void draw(Canvas canvas, OrbitCamera camera) {
    _below = camera.eyeHeight < elevation;
    if (_below) {
      _drawRouting(canvas, camera);
      _drawBody(canvas, camera);
      _drawBase(canvas, camera);
    } else {
      _drawBase(canvas, camera);
      _drawBody(canvas, camera);
      _drawRouting(canvas, camera);
    }
  }

  @override
  String? pick(double x, double y) {
    final board = hasBoard ? _base.pick(x, y) : null;
    return _below
        ? board ?? _body.pick(x, y) ?? super.pick(x, y)
        : super.pick(x, y) ?? _body.pick(x, y) ?? board;
  }
}
