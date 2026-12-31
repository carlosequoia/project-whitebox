import 'dart:typed_data';
import 'dart:ui';

import 'camera.dart';
import 'data.dart';
import 'meshes.dart';
import 'palette.dart';
import 'simulation.dart';

/// Illustrative routes through the existing core schematic. Writeback and
/// retirement are logical events with no dedicated block on this drawing.
class TraceStep {
  const TraceStep(this.title, this.detail, [this.block, this.cacheHit]);
  final bool? cacheHit;
  Color get marker => switch (cacheHit) {
    true => mint,
    false => pink,
    null => butter,
  };
  final String title, detail;
  final int? block;
  Part? get part => block == null ? null : coreParts[block!];
}

class CoreTrace {
  CoreTrace({this.load = false});
  final bool load;
  Op get op => load ? Op.load : Op.add;
  MetricScale get scale => load ? MetricScale.traffic : MetricScale.execution;
  static const _front = [
    TraceStep(
      'Fetch',
      'Read the instruction bytes from the L1 instruction cache.',
      1,
    ),
    TraceStep(
      'Decode',
      'Translate the instruction into internal operations.',
      2,
    ),
    TraceStep(
      'Dispatch',
      'Queue the work until its inputs and an execution unit are available.',
      4,
    ),
  ];
  static const _retire = TraceStep(
    'Retire',
    'Commit the result in program order after all older instructions retire.',
  );
  static const _add = [
    ..._front,
    TraceStep('Execute', 'An integer unit adds the two inputs. 2 + 3 = 5.', 5),
    TraceStep(
      'Write back',
      'The result 5 is ready for operations that depend on R2.',
    ),
    _retire,
  ];
  static const _load = [
    ..._front,
    TraceStep(
      'Address',
      'An address generation unit computes the address of X.',
      6,
    ),
    TraceStep('Load', 'The load requests the data at X.', 8),
    TraceStep(
      'L1 miss',
      'This example starts with X missing from L1 data cache.',
      9,
      false,
    ),
    TraceStep(
      'L2 hit',
      'The private L2 cache has the requested line. X holds 7.',
      10,
      true,
    ),
    TraceStep('Refill', 'The line containing X fills the L1 data cache.', 9),
    TraceStep(
      'Write back',
      'The loaded value 7 is ready for operations that depend on R1.',
    ),
    _retire,
  ];
  List<TraceStep> get steps => load ? _load : _add;
  int index = 0;
  bool playing = false;
  double _elapsed = 0;
  bool _moving = false;
  static const _seconds = 2.5;
  TraceStep get current => steps[index];
  bool get last => index == steps.length - 1;

  void seek(int step) {
    index = step.clamp(0, steps.length - 1);
    _elapsed = 0;
    _moving = false;
    playing = false;
  }

  void toggle() {
    if (last) seek(0);
    playing = !playing;
  }

  bool tick(double dt) {
    if (!playing) return false;
    _elapsed += dt;
    final before = index;
    while (_elapsed >= _seconds && !last) {
      _elapsed -= _seconds;
      _moving = true;
      index++;
    }
    if (last) playing = false;
    return before != index;
  }

  final _path = Path();
  final _xy = Float32List(2);
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _dot = Paint()..strokeCap = StrokeCap.round;

  void draw(Canvas canvas, OrbitCamera camera, double y) {
    if (camera.eyeHeight <= y) return;
    _path.reset();
    for (var i = 0; i <= index; i++) {
      final part = steps[i].part;
      if (part == null) break;
      final x = part.repeat == 1 ? part.x : SiliconMesh.unitX(part, 0);
      final t = _moving && i == index ? (_elapsed / .8).clamp(0.0, 1.0) : 1.0;
      if (i == 0) {
        camera.project(x, y, part.z, _xy, 0);
        _path.moveTo(_xy[0], _xy[1]);
      } else {
        final prev = steps[i - 1].part!;
        final from = prev.repeat == 1 ? prev.x : SiliconMesh.unitX(prev, 0);
        camera.project(
          from + (x - from) * t,
          y,
          prev.z + (part.z - prev.z) * t,
          _xy,
          0,
        );
        _path.lineTo(_xy[0], _xy[1]);
      }
    }
    canvas.drawPath(
      _path,
      _line
        ..strokeWidth = 5
        ..color = const Color(0xdfffffff),
    );
    canvas.drawPath(
      _path,
      _line
        ..strokeWidth = 2
        ..color = scale.colors.last,
    );
    if (current.part == null) return;
    canvas.drawRawPoints(
      PointMode.points,
      _xy,
      _dot
        ..strokeWidth = 14
        ..color = ink,
    );
    canvas.drawRawPoints(
      PointMode.points,
      _xy,
      _dot
        ..strokeWidth = 10
        ..color = current.marker,
    );
  }
}
