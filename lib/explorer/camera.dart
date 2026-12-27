import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Canvas, Offset, Path;

/// World Y is up. The eye orbits the origin at a fixed radius.
class OrbitCamera {
  double yaw = -.58, pitch = .77, zoom = 1, panX = 0, panY = 0;
  double _sin = 0, _cos = 1, _up = 0, _forward = 1;
  double _cx = 0, _cy = 0, _focal = 0;
  static const distance = 15.0;

  void prepare(double width, double height, double bob) {
    _sin = sin(yaw);
    _cos = cos(yaw);
    _up = sin(pitch);
    _forward = cos(pitch);
    _cx = width / 2 + panX;
    _cy = height / 2 + panY + bob;
    _focal = min(width, height) * 1.98 * zoom;
  }

  /// Slide the whole projected model from a parent feature into the view.
  /// Applying this here also transforms the picking geometry and plane.
  void frameFrom(double x, double y, double progress) {
    _cx = x + (_cx - x) * progress;
    _cy = y + (_cy - y) * progress;
    _focal *= progress;
  }

  double depth(double x, double y, double z) =>
      distance - (z * _cos + x * _sin) * _forward - y * _up;

  void project(double x, double y, double z, Float32List out, int offset) {
    final scale = _focal / depth(x, y, z);
    out[offset] = _cx + (x * _cos - z * _sin) * scale;
    out[offset + 1] =
        _cy + ((z * _cos + x * _sin) * _up - y * _forward) * scale;
  }

  // Fit the full rotated board into the available space around the panned
  // center. A manual zoom disables this until the next guided camera move.
  double fitBoard(double width, double height) {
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
    fit = fit.clamp(.1, 1.0);
    _focal *= fit;
    return fit;
  }

  double get eyeHeight => distance * _up;

  /// Homography from a local X/Z plane into the same perspective as project().
  final _plane = Float64List(16);

  /// Returns the scale in screen pixels per world unit at the plane center.
  double onPlane(Canvas canvas, double y) {
    final d = distance - y * _up;
    final px = -_sin * _forward / d, pz = -_cos * _forward / d;
    final f = _focal / d;
    _plane[0] = _cos * f + _cx * px;
    _plane[1] = _sin * _up * f + _cy * px;
    _plane[3] = px;
    _plane[4] = -_sin * f + _cx * pz;
    _plane[5] = _cos * _up * f + _cy * pz;
    _plane[7] = pz;
    _plane[10] = 1;
    _plane[12] = _cx;
    _plane[13] = _cy - y * _forward * f;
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
    yaw = -.58;
    pitch = .77;
    zoom = 1;
    panX = panY = 0;
  }
}
