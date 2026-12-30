import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Canvas, Offset, Path;

/// World Y is up. The eye orbits the origin at a fixed radius.
class OrbitCamera {
  double yaw = -.58, pitch = .77, zoom = 1, panX = 0, panY = 0;
  double _sin = 0, _cos = 1, _up = 0, _forward = 1;
  double _cx = 0, _cy = 0, _focal = 0;
  // During level navigation the child board occupies a rectangular part
  // in the parent's world. Fold its transform into the camera once per frame.
  double _xx = 1, _xz = 0, _zx = 0, _zz = 1, _ys = 1;
  double _x0 = 0, _y0 = 0, _z0 = 0;
  static const distance = 15.0;
  double get centerX => _cx;
  double get centerY => _cy;
  double get focal => _focal;
  // During frameFrom the ordinary orbit angles no longer describe the
  // projected board. Its independent depth and width scales are changing.
  bool get framingLevel => _ys != 1;

  // Pan is measured in logical pixels, but focal length follows the shorter
  // viewport side. Keep a point at the center fixed when that side changes.
  double _span = 0;
  double get viewportSpan => _span;
  double scaleFrom(double previous) =>
      previous > 0 && _span > 0 ? _span / previous : 1;

  double resizeViewport(double width, double height) {
    final next = min(width, height);
    if (next <= 0 || !next.isFinite || next == _span) return 1;
    final previous = _span;
    _span = next;
    final ratio = scaleFrom(previous);
    panX *= ratio;
    panY *= ratio;
    return ratio;
  }

  void prepare(double width, double height, double bob) {
    _sin = sin(yaw);
    _cos = cos(yaw);
    _up = sin(pitch);
    _forward = cos(pitch);
    _xx = _zz = _cos;
    _zx = _sin;
    _xz = -_sin;
    _ys = 1;
    _x0 = _y0 = _z0 = 0;
    _cx = width / 2 + panX;
    _cy = height / 2 + panY + bob;
    _focal = min(width, height) * 1.98 * zoom;
  }

  /// At zero, the board fits the selected surface, including its aspect
  /// ratio and perspective. At one, use the child's ordinary camera.
  void frameFrom(
    OrbitCamera parent,
    double x,
    double y,
    double z,
    double widthScale,
    double depthScale,
    double progress,
  ) {
    final remaining = 1 - progress;
    final angle = yaw + ((parent.yaw - yaw + pi) % (2 * pi) - pi) * remaining;
    final tilt = pitch + (parent.pitch - pitch) * remaining;
    final c = cos(angle), s = sin(angle);
    _up = sin(tilt);
    _forward = cos(tilt);
    _cx += (parent._cx - _cx) * remaining;
    _cy += (parent._cy - _cy) * remaining;
    _focal += (parent._focal - _focal) * remaining;
    // Equal changes in magnification look more even across a tiny core
    // and a wide I/O die. Preserve the exact endpoint for the cross-fade.
    final sx = progress == 0 ? widthScale : exp(log(widthScale) * remaining);
    final sz = progress == 0 ? depthScale : exp(log(depthScale) * remaining);
    _xx = c * sx;
    _xz = -s * sz;
    _zx = s * sx;
    _zz = c * sz;
    _x0 = (x * c - z * s) * remaining;
    _y0 = y * remaining;
    _z0 = (x * s + z * c) * remaining;
    _ys = progress;
  }

  double depth(double x, double y, double z) =>
      distance - (_zx * x + _zz * z + _z0) * _forward - (y * _ys + _y0) * _up;

  void project(double x, double y, double z, Float32List out, int offset) {
    final forward = _zx * x + _zz * z + _z0;
    final height = y * _ys + _y0;
    final scale = _focal / (distance - forward * _forward - height * _up);
    out[offset] = _cx + (_xx * x + _xz * z + _x0) * scale;
    out[offset + 1] = _cy + (forward * _up - height * _forward) * scale;
  }

  double _boardFit = 1;

  // Manual gestures start from the last visible projection. Keep its scale
  // for both geometry and labels until the next guided camera move.
  double fitBoard(double width, double height, {bool refit = true}) {
    if (!refit) {
      _focal *= _boardFit;
      return _boardFit;
    }
    var fit = 1.0;
    for (int i = 0; i < 8; i++) {
      final x = i.isEven ? -3.26 : 3.26,
          z = i & 2 == 0 ? -3.84 : 3.84,
          y = i & 4 == 0 ? -.28 : .2;
      final f = _focal / depth(x, y, z);
      final u = (x * _cos - z * _sin) * f,
          v = ((z * _cos + x * _sin) * _up - y * _forward) * f;
      if (u.abs() > .001) {
        fit = min(fit, ((u > 0 ? width - _cx : _cx) - 5) / u.abs());
      }
      if (v.abs() > .001) {
        fit = min(fit, ((v > 0 ? height - _cy : _cy) - 5) / v.abs());
      }
    }
    _boardFit = fit.clamp(.1, 1.0);
    _focal *= _boardFit;
    return _boardFit;
  }

  double get eyeHeight => (distance * _up - _y0) / max(_ys, .000001);

  /// Homography from a local X/Z plane into the same perspective as project().
  final _plane = Float64List(16);

  /// Returns the scale in screen pixels per world unit at the plane center.
  double onPlane(Canvas canvas, double y) {
    final height = y * _ys + _y0;
    final d = distance - _z0 * _forward - height * _up;
    final px = -_zx * _forward / d, pz = -_zz * _forward / d;
    final f = _focal / d;
    _plane[0] = _xx * f + _cx * px;
    _plane[1] = _zx * _up * f + _cy * px;
    _plane[3] = px;
    _plane[4] = _xz * f + _cx * pz;
    _plane[5] = _zz * _up * f + _cy * pz;
    _plane[7] = pz;
    _plane[10] = 1;
    _plane[12] = _cx + _x0 * f;
    _plane[13] = _cy + (_z0 * _up - height * _forward) * f;
    _plane[15] = 1;
    canvas.transform(_plane);
    return f;
  }

  /// Apply the last plane transform to geometry before stroking it on screen.
  void projectPlanePath(Path source, Path target) {
    target
      ..reset()
      ..addPath(source, Offset.zero, matrix4: _plane);
  }

  /// Invert the last onPlane transform for screen-space hit tests.
  void planePoint(double sx, double sy, Float32List out) {
    final a = _plane[0] - sx * _plane[3], b = _plane[4] - sx * _plane[7];
    final c = _plane[1] - sy * _plane[3], d = _plane[5] - sy * _plane[7];
    final u = sx - _plane[12], v = sy - _plane[13], det = a * d - b * c;
    out[0] = (u * d - b * v) / det;
    out[1] = (a * v - u * c) / det;
  }

  void reset() {
    _boardFit = 1;
    yaw = -.58;
    pitch = .77;
    zoom = 1;
    panX = panY = 0;
  }
}
