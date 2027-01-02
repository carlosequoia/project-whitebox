part of 'meshes.dart';

/// Shared transforms for drawing, picking, labels and camera flights.
abstract class PackageMesh extends Mesh {
  double _lidLift = 0;
  double get lidLift => _lidLift;
  double get boardLift => elevation;
  // Computing a lift must never instantiate the 1024² Canvas routing texture.
  double get dieLift => math.max(elevation, -.21 * (1 - _spread));
  double get dieScale => 1;
  double get contactAnchor => packageParts.last.x;
  double _spread = 0;
  @override
  set spread(double value) {
    _spread = value;
    // Lift the lid first, then lower the populated substrate.
    final drop = (value - .12).clamp(0.0, .88) / .88;
    elevation = -2.45 * drop;
    _lidLift = 2.2 * math.min(1, value * 1.12);
  }
}

/// A single extruded perimeter with two recessed bays per side. The upper
/// ring follows the same vertices, inset even at the concave corners.
class _CanvasPackage extends PackageMesh {
  static const _top = .47, _bottom = -.24;
  final _shell = Mesh(), _recess = Mesh(), _caps = Mesh();
  Mesh? _exposed;
  Mesh get _silicon => _exposed ??= modelFor(Level.dies, includeBoard: false);
  @override
  void dispose() => _exposed?.dispose();
  static final _shadowTints = List.generate(
    40,
    (i) => Color.fromARGB(119 - i * 3, 3, 31, 37),
  );
  @override
  set spread(double value) {
    super.spread = value;
    _caps.elevation = boardLift;
    _shell.elevation = _recess.elevation = lidLift;
  }

  final _outline = Path(),
      _footprint = Path(),
      _contacts = Path(),
      _grain = Path();
  final _ring = _perimeter(.045);
  late final Float32List _projected = Float32List(_ring.length);
  bool _showLid = false, _showPads = false, _below = false;
  final _hit = Float32List(2);
  late OrbitCamera _camera;
  final _flat = Paint();
  final _gold = Paint()
    ..shader = Gradient.linear(
      const Offset(-2, -1),
      const Offset(2, 1),
      const [
        Color(0xffcc913c),
        Color(0xffffe996),
        Color(0xffe5a942),
        Color(0xffffdc7b),
        Color(0xffb88333),
      ],
      const [0, .25, .5, .75, 1],
    );
  final _seats = Path(), _bumps = Path();
  final _seatShadow = Paint()
    ..color = const Color(0x80072531)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .075);
  final _brushed = Paint()
    ..shader = Gradient.linear(
      const Offset(-2, -1.3),
      const Offset(2, 1.3),
      const [
        Color(0xffa3aebc),
        Color(0xffe1e5e8),
        Color(0xffb0bac4),
        Color(0xffeef0f0),
        Color(0xffa1adba),
      ],
      const [0, .28, .55, .79, 1],
    );
  final _shine = Paint()
    ..shader = Gradient.radial(Offset.zero, 1.8, const [
      Color(0xafffffff),
      Color(0x00ffffff),
    ]);
  final _shade = Paint()
    ..color = const Color(0x77031f25)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .08
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .05);
  final _etch = _engraving(), _projectedEtch = Path();
  final _pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Float32List _perimeter(double inset) {
    final end = 2.04 - inset,
        floor = 1.55 - inset,
        outer = 1.38 + inset,
        neck = .28 - inset;
    final edge = [
      -end,
      -end,
      -outer,
      -end,
      -outer,
      -floor,
      -neck,
      -floor,
      -neck,
      -end,
      neck,
      -end,
      neck,
      -floor,
      outer,
      -floor,
      outer,
      -end,
    ];
    final out = Float32List(edge.length * 4);
    for (int side = 0; side < 4; side++) {
      for (int i = 0; i < edge.length; i += 2) {
        final n = side * edge.length + i;
        out[n] = edge[i];
        out[n + 1] = edge[i + 1];
        final x = edge[i];
        edge[i] = -edge[i + 1];
        edge[i + 1] = x;
      }
    }
    return out;
  }

  _CanvasPackage() {
    final lid = packageParts[0].name, substrate = packageParts[1].name;
    box(substrate, 0, -.12, 0, 4.5, .24, 4.5, 0x16655b, 0);
    // Copper tooling marks and short traces at the perimeter.
    for (final side in [-1.0, 1.0]) {
      for (var i = -7; i <= 7; i++) {
        final v = i * .24;
        box(substrate, v, .002, side * 2.14, .055, 0, .04, 0xb89c5e, 1);
        box(substrate, side * 2.14, .002, v, .04, 0, .055, 0xb89c5e, 1);
        box(substrate, v, .001, side * 1.93, .012, 0, .37, 0x377868, 1);
        box(substrate, side * 1.93, .001, v, .37, 0, .012, 0x377868, 1);
      }
    }
    seal();
    // The pad fields line up with the actual die footprints as the stack opens.
    for (final die in dies) {
      final x = die.x - die.width / 2, z = die.z - die.depth / 2;
      _seats.addRect(Rect.fromLTWH(x, z, die.width, die.depth));
      final columns = (die.width / .17).floor();
      final rows = (die.depth / .17).floor();
      for (int i = 0; i < columns; i++) {
        for (int j = 0; j < rows; j++) {
          _bumps.addRect(
            Rect.fromLTWH(
              x + (i + .5) * die.width / columns - .027,
              z + (j + .5) * die.depth / rows - .027,
              .054,
              .054,
            ),
          );
        }
      }
    }
    final base = _perimeter(0);
    for (int i = 0; i < base.length; i += 2) {
      final j = (i + 2) % base.length;
      final x = base[i], z = base[i + 1], u = base[j], v = base[j + 1];
      if (i == 0) {
        _outline.moveTo(_ring[i], _ring[i + 1]);
        _footprint.moveTo(x, z);
      } else {
        _outline.lineTo(_ring[i], _ring[i + 1]);
        _footprint.lineTo(x, z);
      }
      final outer = x == u ? x.abs() > 2 : z.abs() > 2;
      final inset = x == u
          ? (x.abs() - 1.55).abs() < .01
          : (z.abs() - 1.55).abs() < .01;
      // The back of a bay lies behind its capacitors. Its cheeks and
      // outside lip can occlude them as the eye approaches the horizon.
      final tint = outer
          ? (v > z || x > u ? 0x84929f : 0xadb8c2)
          : inset
          ? 0x596572
          : 0x75818f;
      (inset ? _recess : _shell)._quad(
        lid,
        [u, .42, v, x, .42, z, x, 0, z, u, 0, v],
        tint,
        inset
            ? 1
            : outer
            ? 5
            : 4,
      );
      _shell._quad(
        lid,
        [
          _ring[j],
          _top,
          _ring[j + 1],
          _ring[i],
          _top,
          _ring[i + 1],
          x,
          .42,
          z,
          u,
          .42,
          v,
        ],
        v > z || x > u ? 0xbec7cf : 0xf8fbff,
        6,
      );
    }
    _outline.close();
    _footprint.close();
    for (final side in [-1.0, 1.0]) {
      for (final p in [-1.16, -.84, -.52, .52, .84, 1.16]) {
        for (final alongX in [false, true]) {
          final x = alongX ? p : side * 1.85, z = alongX ? side * 1.85 : p;
          _caps.box(
            substrate,
            x,
            .057,
            z,
            alongX ? .195 : .32,
            .114,
            alongX ? .32 : .195,
            0x313c47,
            2,
          );
          for (final edge in [-.115, .115]) {
            _caps.box(
              substrate,
              x + (alongX ? 0 : edge),
              .116,
              z + (alongX ? edge : 0),
              alongX ? .195 : .08,
              0,
              alongX ? .08 : .195,
              0xc6b895,
              3,
            );
          }
        }
      }
    }
    _shell.seal();
    _caps.seal();
    _recess.seal();
    for (int i = -11; i <= 11; i++) {
      for (int j = -11; j <= 11; j++) {
        if (i.abs() < 3 && j.abs() < 3) continue;
        _contacts.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(i * .183, j * .183),
              width: .139,
              height: .139,
            ),
            const Radius.circular(.038),
          ),
        );
      }
    }
    final rng = math.Random(9900);
    for (int i = 0; i < 380; i++) {
      final x = rng.nextDouble() * 5 - 3, z = rng.nextDouble() * 4.1 - 2.05;
      _grain
        ..moveTo(x, z)
        ..lineTo(x + .3 + rng.nextDouble() * 1.8, z);
    }
  }

  @override
  void draw(Canvas canvas, OrbitCamera camera) {
    _camera = camera;
    final top = _top + lidLift;
    _below = camera.eyeHeight <= boardLift;
    _showPads = camera.eyeHeight < _bottom + boardLift;
    _showLid = camera.eyeHeight > top;
    if (_below) {
      _shell.draw(canvas, camera);
      _caps.draw(canvas, camera);
      _recess.draw(canvas, camera);
    }
    super.draw(canvas, camera);
    if (_showPads) {
      canvas.save();
      camera.onPlane(canvas, _bottom + boardLift);
      canvas.drawPath(_contacts, _gold);
      canvas.restore();
    }
    if (!_below) {
      if (_spread >= .08) {
        canvas.save();
        camera.onPlane(canvas, boardLift + .003);
        canvas.drawPath(_seats, _seatShadow);
        canvas.drawPath(_seats, _flat..color = const Color(0xff103f42));
        canvas.drawPath(_bumps, _gold);
        canvas.restore();
      }
      if (_spread < .6) {
        canvas.save();
        camera.onPlane(canvas, boardLift);
        _shade.color = _shadowTints[(_spread * 65).round()];
        canvas.drawPath(_footprint, _shade);
        canvas.restore();
      }
      if (_spread < .08) _recess.draw(canvas, camera);
      _caps.draw(canvas, camera);
      if (_spread >= .08) {
        _silicon.elevation = dieLift;
        _silicon.signalTime = signalTime;
        _silicon.draw(canvas, camera);
        _recess.draw(canvas, camera);
      }
      _shell.draw(canvas, camera);
    }
    if (!_showLid) return;
    for (int i = 0; i < _ring.length; i += 2) {
      camera.project(_ring[i], top, _ring[i + 1], _projected, i);
    }
    canvas.save();
    final scale = camera.onPlane(canvas, top);
    canvas.drawPath(_outline, _brushed);
    canvas.clipPath(_outline);
    canvas.save();
    canvas.translate(
      1.45 * math.sin(camera.yaw),
      -.85 + .45 * math.cos(camera.pitch * 2),
    );
    canvas.scale(1, .72);
    canvas.drawRect(const Rect.fromLTRB(-2, -2, 2, 2), _shine);
    canvas.restore();
    canvas.drawPath(
      _grain,
      _pen
        ..color = const Color(0x42ffffff)
        ..strokeWidth = .006,
    );
    canvas.restore();

    // CanvasKit can drop pieces of thin strokes under perspective. Project
    // the lettering first so the stroke and highlight use screen pixels.
    final width = math.min(
      .035 * scale,
      .10 * scale * (camera.eyeHeight - top) / OrbitCamera.distance,
    );
    if (width < .3) return;
    camera.projectPlanePath(_etch, _projectedEtch);
    canvas.save();
    canvas.translate(0, width * .4);
    canvas.drawPath(
      _projectedEtch,
      _pen
        ..color = const Color(0xccffffff)
        ..strokeWidth = width,
    );
    canvas.restore();
    canvas.drawPath(
      _projectedEtch,
      _pen
        ..color = const Color(0xff465262)
        ..strokeWidth = width,
    );
  }

  // Same projected concave polygon used by the lid, without a picking mesh.
  bool _onLid(double x, double y) {
    var inside = false;
    for (int i = 0, j = _ring.length - 2; i < _ring.length; j = i, i += 2) {
      final a = _projected[i + 1], b = _projected[j + 1];
      if ((a > y) != (b > y) &&
          x <
              _projected[i] +
                  (y - a) * (_projected[j] - _projected[i]) / (b - a)) {
        inside = !inside;
      }
    }
    return inside;
  }

  @override
  String? pick(double x, double y) {
    if (_showLid && _onLid(x, y)) return packageParts.first.name;
    final board = super.pick(x, y);
    if (_showPads && board != null) {
      _camera.planePoint(x, y, _hit);
      final i = (_hit[0] / .183).round(), j = (_hit[1] / .183).round();
      if (i.abs() <= 11 &&
          j.abs() <= 11 &&
          (i.abs() >= 3 || j.abs() >= 3) &&
          (_hit[0] - .183 * i).abs() < .07 &&
          (_hit[1] - .183 * j).abs() < .07) {
        return packageParts.last.name;
      }
    }
    final wall = _shell.pick(x, y);
    final back = _recess.pick(x, y);
    final cap = _caps.pick(x, y);
    if (_below) return board ?? back ?? cap ?? wall;
    if (_spread >= .08) {
      return wall ?? back ?? _silicon.pick(x, y) ?? cap ?? board;
    }
    return wall ?? cap ?? back ?? board;
  }
}

// Monoline engraving in lid coordinates. Rounded bowls and cut terminals
// keep the two lines legible under oblique projection.
Path _engraving() {
  final p = Path();
  // R Y Z E N   9
  p
    ..moveTo(-1.12, -.13)
    ..lineTo(-1.12, -.52)
    ..lineTo(-.97, -.52);
  // Use an explicit half ellipse. Perspective stroking can collapse a short
  // cubic on the web renderer. These points are built once, in lid space.
  for (int i = 1; i <= 24; i++) {
    final angle = math.pi * (i / 24 - .5);
    p.lineTo(-.97 + .12 * math.cos(angle), -.415 + .105 * math.sin(angle));
  }
  p
    ..lineTo(-1.12, -.31)
    ..moveTo(-.99, -.31)
    ..lineTo(-.85, -.13)
    ..moveTo(-.75, -.52)
    ..lineTo(-.62, -.32)
    ..lineTo(-.49, -.52)
    ..moveTo(-.62, -.32)
    ..lineTo(-.62, -.13)
    ..moveTo(-.39, -.52)
    ..lineTo(-.13, -.52)
    ..lineTo(-.39, -.13)
    ..lineTo(-.13, -.13)
    ..moveTo(.22, -.52)
    ..lineTo(-.01, -.52)
    ..lineTo(-.01, -.13)
    ..lineTo(.22, -.13)
    ..moveTo(-.01, -.33)
    ..lineTo(.18, -.33)
    ..moveTo(.35, -.13)
    ..lineTo(.35, -.52)
    ..lineTo(.61, -.13)
    ..lineTo(.61, -.52);
  void nine(double x, double y, double w) {
    p
      ..addOval(Rect.fromLTWH(x, y, w, .88 * w))
      ..moveTo(x + w, y + .44 * w)
      ..cubicTo(
        x + w,
        y + 1.12 * w,
        x + .82 * w,
        y + 1.5 * w,
        x + .17 * w,
        y + 1.5 * w,
      );
  }

  nine(.86, -.52, .26);
  nine(-1.12, .04, .36);
  nine(-.65, .04, .36);
  for (final x in [-.18, .29]) {
    p.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, .04, .36, .54),
        const Radius.circular(.17),
      ),
    );
  }
  p
    ..moveTo(.78, .04)
    ..lineTo(1.12, .58)
    ..moveTo(1.12, .04)
    ..lineTo(.78, .58);
  return p;
}
