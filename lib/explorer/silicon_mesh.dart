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
      if (patterned) _connect();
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
        _contact.addRect(r.inflate(.028));
        if (!patterned) continue;
        if (level == Level.dies) {
          _preview(part, r);
        } else {
          _art.layout(part, r);
        }
      }
    }
    if (patterned) _texture = _bakeRouting();
    _body.seal();
    seal();
  }

  final Level level;
  final bool hasBoard, patterned;
  final _base = Mesh(), _body = Mesh();
  final _pads = Path(), _feet = Path(), _edges = Path(), _finish = Path();
  final _art = _Circuitry();
  final _links = _Routes();
  final _contact = Path();
  static final _shadows = List.generate(
    33,
    (i) => Color.fromARGB(102 - i * 3, 3, 15, 30),
  );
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
        Color(0x46b6fff5),
        Color(0x65fff5da),
        Color(0x30c1daff),
        Color(0x04dbefff),
        Color(0x30102345),
      ],
      const [0, .31, .46, .49, .52, .69, 1],
    );
  bool coated = false;
  late final _film = Paint()
    ..shader = Gradient.linear(
      const Offset(-2.6, 0),
      const Offset(2.6, 0),
      const [
        Color(0x03123357),
        Color(0x239269dc),
        Color(0x033459ab),
        Color(0x2b77fafb),
        Color(0x29fff2bb),
        Color(0x03123357),
      ],
      const [0, .21, .38, .55, .68, 1],
    );
  double _spread = 0;
  double lightOffset = 0;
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
      _art.layout(block, area);
    }
  }

  // Links lie on the carrier below the blocks so their ends disappear
  // under the silicon at oblique angles and reappear in Layers.
  void _connect() {
    switch (level) {
      case Level.dies:
        for (final sign in [-1.0, 1.0]) {
          _links.bundle(
            Offset(sign * 1.04, -.55),
            Offset(sign * .80, .25),
            count: 9,
          );
          for (int i = 0; i < 3; i++) {
            _links.bundle(
              Offset(sign * (1.71 + i * .14), .2),
              Offset(sign * (1.31 + i * .14), 1.92),
              count: 3,
              pitch: .034,
            );
          }
          _links.bundle(
            Offset(sign * 1.44, -1.72),
            Offset(sign * 1.18, -2.09),
            count: 7,
          );
        }
      case Level.ccd:
        for (final site in ccdParts) {
          if (site.inside != Level.core) continue;
          _links.bundle(
            Offset(site.x, site.z),
            Offset(site.x * .85, site.z * .25),
            count: 7,
          );
        }
      case Level.io:
        for (final sign in [-1.0, 1.0]) {
          _links.bundle(
            Offset(sign * 1.05, -1.32),
            Offset(sign * .82, -.2),
            count: 9,
          );
          _links.bundle(
            Offset(sign * .82, .2),
            Offset(sign * 1.05, 1.32),
            count: 9,
          );
        }
      case Level.core:
        for (final sign in [-1.0, 1.0]) {
          _links.bundle(Offset(sign * 1.15, -1.7), Offset(sign * .92, -.35));
          _links.bundle(Offset(sign * .92, -.35), Offset(sign * 1.32, 1.77));
        }
      case Level.package:
        break;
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
    canvas.drawPath(
      _contact,
      _paintFlat..color = _shadows[(_spread * 32).round()],
    );
    canvas.drawPath(_feet, _paintFlat..color = const Color(0xff0c2032));
    _links.drawMetal(canvas);
    _links.drawPulses(canvas, signalTime);
    canvas.drawPath(_pads, _paintFlat..color = const Color(0xffdfbc75));
    if (_spread > 0) {
      canvas.drawPath(_art.vias, _paintFlat..color = const Color(0xffd6ae67));
    }
    canvas.restore();
  }

  void _drawBody(Canvas canvas, OrbitCamera camera) {
    _body.elevation = elevation;
    _body._drawLayer(canvas, camera, _stationary);
    if (_spread == 0 || camera.eyeHeight <= elevation + .137) return;
    canvas.save();
    camera.onPlane(canvas, elevation + .137);
    canvas.drawPath(_art.banks, _paintFlat..color = const Color(0x990b2443));
    canvas.drawPath(_art.vias, _paintFlat..color = const Color(0xffffce79));
    canvas.restore();
  }

  // Bake the fixed paths once. Mipmaps filter subpixel gates during tilts
  // and flights. Reflections and signals stay live on the same plane.
  static const _pixels = 1024;
  static const _source = Rect.fromLTWH(0, 0, 1024, 1024);
  static const _board = Rect.fromLTWH(
    -boardSize / 2,
    -boardSize / 2,
    boardSize,
    boardSize,
  );
  final _sampling = Paint()..filterQuality = FilterQuality.medium;
  Image? _texture;

  Image _bakeRouting() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(_pixels / boardSize)
      ..translate(boardSize / 2, boardSize / 2);
    if (_inlays.isNotEmpty) {
      canvas.drawPath(_finish, _paintFlat..color = const Color(0xff1e3956));
      for (int i = 0; i < _inks.length; i++) {
        final color = _inks[i];
        canvas.drawPath(_inlays[color]!, _paintFlat..color = color);
      }
    }
    _art.draw(canvas);
    _wire(canvas, _edges, const Color(0xb8efffff), .014);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(_pixels, _pixels);
    } finally {
      picture.dispose();
    }
  }

  @override
  void dispose() {
    _texture?.dispose();
    _texture = null;
    _body.dispose();
    _base.dispose();
    super.dispose();
  }

  void _drawRouting(Canvas canvas, OrbitCamera camera) {
    final rest = elevation;
    elevation = rest + _spread * 1.52;
    _drawLayer(canvas, camera, _stationary);
    elevation = rest;
    if (!patterned || camera.eyeHeight <= surface) return;
    canvas.save();
    camera.onPlane(canvas, surface);
    canvas.drawImageRect(_texture!, _source, _board, _sampling);
    _art.routes.drawPulses(canvas, signalTime);
    canvas.save();
    canvas.clipPath(_finish, doAntiAlias: false);
    if (coated) {
      canvas.save();
      canvas.rotate(.46 + lightOffset);
      canvas.translate(
        1.25 * math.sin(camera.yaw - lightOffset) + .8 * math.cos(camera.pitch),
        0,
      );
      canvas.drawRect(const Rect.fromLTRB(-6, -6, 6, 6), _film);
      canvas.restore();
    }
    canvas.translate(
      1.6 * math.sin(camera.yaw + lightOffset),
      .6 * math.cos(camera.pitch),
    );
    if (lightOffset != 0) canvas.rotate(lightOffset);
    canvas.drawRect(const Rect.fromLTRB(-5, -5, 5, 5), _reflection);
    canvas.restore();
    _wire(canvas, _focus, const Color(0xffffffff), .032);
    canvas.restore();
  }

  bool _below = false, _stationary = false;
  double _yaw = 0, _pitch = 0, _cx = 0, _cy = 0, _focal = -1;
  double _lastSpread = 0, _lastElevation = 0;

  // Only the solid fills and rims are static. Keep pulses, lighting and
  // focus live. Moving cameras and fitted level transitions draw directly.
  void _checkProjection(OrbitCamera camera) {
    _stationary =
        !camera.framingLevel &&
        camera.focal == _focal &&
        camera.centerX == _cx &&
        camera.centerY == _cy &&
        camera.yaw == _yaw &&
        camera.pitch == _pitch &&
        elevation == _lastElevation &&
        _spread == _lastSpread;
    if (_stationary) return;
    _focal = camera.framingLevel ? -1 : camera.focal;
    _cx = camera.centerX;
    _cy = camera.centerY;
    _yaw = camera.yaw;
    _pitch = camera.pitch;
    _lastElevation = elevation;
    _lastSpread = _spread;
  }

  @override
  void draw(Canvas canvas, OrbitCamera camera) {
    _checkProjection(camera);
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
