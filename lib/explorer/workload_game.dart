import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'camera.dart';
import 'data.dart';
import 'game_lifecycle.dart';
import 'heat_trace.dart';
import 'meshes.dart';
import 'palette.dart';
import 'workload.dart';

enum WorkloadView { activity, cache, thermal }

/// A live pass over the delidded package. Painting and picking use the same
/// perspective plane on top of the existing silicon mesh.
class WorkloadGame extends Game with GameLifecycle {
  WorkloadGame({this.live = false}) {
    resetView();
    // Keep routing clear of the die footprints. These marks sit on the
    // substrate, below the interactive plane.
    for (final sign in [-1, 1]) {
      for (int i = 0; i < 8; i++) {
        final x = sign * (1.70 + i * .062);
        final z = 1.62 + i * .058;
        _routes
          ..moveTo(x, .16)
          ..lineTo(x, z - .22)
          ..lineTo(x - sign * .22, z)
          ..lineTo(sign * .15, z);
        _pads.addRect(
          Rect.fromCenter(center: Offset(x, .14), width: .038, height: .061),
        );
        _pads.addRect(
          Rect.fromCenter(
            center: Offset(sign * .13, z),
            width: .055,
            height: .034,
          ),
        );
      }
    }
  }
  // The live map replaces the static routing artwork on these faces.
  final mesh = SiliconMesh(Level.dies, true, patterned: false);
  final orbit = OrbitCamera();
  final revision = ValueNotifier(0);
  final bool live;
  late WorkloadClock clock = live
      ? (WorkloadClock(WorkloadRun.live(CpuPreset.rendering))..playing = true)
      : WorkloadClock(WorkloadRun.preset(CpuPreset.gaming));
  CoreSite? selected;
  WorkloadView view = WorkloadView.activity;
  late HeatTrace heatTrace = HeatTrace(clock.run);
  bool get thermal => view == WorkloadView.thermal;

  void choose(CpuPreset preset) {
    setRun(live ? WorkloadRun.live(preset) : WorkloadRun.preset(preset));
  }

  void setRun(WorkloadRun run) {
    assert(run.paired == live);
    final prior = clock;
    clock = WorkloadClock(run)
      ..speed = prior.speed
      ..playing = live && prior.playing;
    heatTrace = HeatTrace(run);
    if (!live) selected = run.code == null ? null : coreSites.first;
    revision.value++;
  }

  void toggle() {
    clock.toggle();
    revision.value++;
  }

  void seek(int tick) {
    clock.seek(tick);
    revision.value++;
  }

  void changeSpeed() {
    clock.speed = clock.speed == 2 ? .5 : clock.speed * 2;
    revision.value++;
  }

  void toggleView(WorkloadView mode) {
    view = view == mode ? WorkloadView.activity : mode;
    revision.value++;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    orbit.resizeViewport(size.x, size.y);
  }

  void resetView() {
    orbit
      ..reset()
      ..pitch = 1.19
      ..yaw = -.08
      ..zoom = 1.43;
  }

  void move(double dx, double dy, double scale, bool pan) {
    final previous = orbit.zoom;
    orbit.zoom = (orbit.zoom * scale).clamp(.75, 3.5);
    if (pan) {
      final ratio = orbit.zoom / previous;
      orbit.panX = (orbit.panX * ratio + dx).clamp(-size.x * .45, size.x * .45);
      orbit.panY = (orbit.panY * ratio + dy).clamp(-size.y * .45, size.y * .45);
    } else {
      orbit.yaw += dx * .009;
      orbit.pitch = (orbit.pitch - dy * .009).clamp(.65, 1.53);
    }
  }

  final _hit = Float32List(2);
  static double siteX(CoreSite site) =>
      dies[site.ccd].x + ccdParts[site.site].x * .403;
  static double siteZ(CoreSite site) =>
      dies[site.ccd].z + ccdParts[site.site].z * .307;

  void tap(Offset point) {
    orbit.planePoint(point.dx, point.dy, _hit);
    CoreSite? picked;
    for (final site in coreSites) {
      if ((_hit[0] - siteX(site)).abs() < .21 &&
          (_hit[1] - siteZ(site)).abs() < .21) {
        picked = site;
        break;
      }
    }
    selected = selected == picked ? null : picked;
    revision.value++;
  }

  @override
  void update(double dt) {
    if (clock.advance(dt)) revision.value++;
  }

  static const active = mint, waiting = lavender, idle = panel;
  static final ramp = List.generate(5, (i) => Color.lerp(panel, sky, i / 4)!);
  static final heatRamp = List.generate(
    6,
    (i) => Color.lerp(sky, lavender, i / 5)!,
  );
  static final _thermalColors = List.generate(
    101,
    (i) => Color.lerp(sky, lavender, i / 100)!,
  );

  Color _heatColor(int zone) =>
      _thermalColors[(heatTrace.sample(clock, zone) * 100).round()];

  final _routes = Path(), _pads = Path();
  final _tracePaint = Paint()
    ..color = const Color(0xff66b4a3)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .012;
  final _paint = Paint();
  final _edge = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = .017;
  final _ring = Paint()
    ..color = butter
    ..style = PaintingStyle.stroke
    ..strokeWidth = .04;
  final _outer = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = .068;
  final _barPath = Path();
  static const _badge = Rect.fromLTRB(-.43, -.995, .43, -.72),
      _die = Rect.fromLTRB(-.87, -.61, .87, .61),
      _tile = Rect.fromLTRB(-.19, -.18, .19, .18),
      _left = Rect.fromLTRB(-.19, -.18, 0, .18),
      _right = Rect.fromLTRB(0, -.18, .19, .18),
      _bank = Rect.fromLTRB(-.064, -.115, .064, .115),
      _io = Rect.fromLTRB(-1.55, .05, 1.55, 1.55),
      _bus = Rect.fromLTRB(-1.43, .18, 1.43, .62),
      _controller = Rect.fromLTRB(-1.43, .73, 1.43, 1.39),
      _lane = Rect.fromLTRB(-.072, -.36, .072, .18),
      _meter = Rect.fromLTRB(-.021, -.044, .021, .044),
      _packet = Rect.fromLTRB(-.028, -.054, .028, .054);
  final _cross = Path()
    ..moveTo(-.08, -.08)
    ..lineTo(.08, .08)
    ..moveTo(-.08, .08)
    ..lineTo(.08, -.08);
  static TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        fontFamily: mono,
        fontWeight: FontWeight.bold,
        fontSize: 32,
        color: ink,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final _numbers = [for (int i = 1; i <= 12; i++) _text('$i')];
  final _labels = [
    _text(dies[0].name),
    _text(dies[1].name),
    _text('L3'),
    _text('Infinity Fabric'),
    _text('I/O die'),
    _text('Memory controller'),
  ];

  void _label(
    Canvas canvas,
    TextPainter text,
    double x,
    double z,
    double scale,
  ) {
    canvas.save();
    canvas.translate(x, z);
    canvas.scale(scale / 32);
    canvas.translate(-text.width / 2, -text.height / 2);
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _rect(Canvas canvas, Rect rect, Color color) =>
      canvas.drawRect(rect, _paint..color = color);

  static const _thread = Rect.fromLTRB(-.095, -.18, .095, .18),
      _dash = Rect.fromLTRB(-.055, -.018, .055, .018),
      _tag = Rect.fromLTRB(-.107, -.087, .107, .087);

  void _meterBar(
    Canvas canvas,
    double x,
    double y,
    double width,
    double height,
  ) {
    if (width <= 0 || height <= 0) return;
    _barPath
      ..reset()
      ..moveTo(x, y)
      ..relativeLineTo(width, 0)
      ..relativeLineTo(0, height)
      ..relativeLineTo(-width, 0)
      ..close();
    canvas.drawPath(_barPath, _paint..color = ink);
  }

  // Match the legend even in grayscale. A moving dot is active, a short
  // stroke is waiting and a blank strip is idle.
  void _activity(Canvas canvas, Activity activity, double distance) {
    if (activity == Activity.idle) return;
    canvas.save();
    canvas.translate(0, -.125);
    if (activity == Activity.active) {
      canvas.translate((clock.position - clock.index - .5) * distance, 0);
      canvas.drawCircle(Offset.zero, .036, _paint..color = ink);
    } else {
      _rect(canvas, _dash, ink);
    }
    canvas.restore();
  }

  Color _stateColor(Activity state) => switch (state) {
    Activity.active => active,
    Activity.idle => idle,
    _ => waiting,
  };

  void _threads(Canvas canvas, CoreTick state, int core) {
    for (int i = 0; i < 2; i++) {
      final activity = state.threads[i].activity;
      canvas.save();
      canvas.translate(i == 0 ? -.095 : .095, 0);
      _rect(canvas, _thread, _stateColor(activity));
      _activity(canvas, activity, .078);
      final count = min(4, i == 0 ? state.l1 : state.l2);
      _meterBar(canvas, -.075, .118, count * .0375, .035);
      canvas.restore();
    }
    _meterBar(canvas, -.007, -.18, .014, .36);
    _rect(canvas, _tag, panel);
    _label(canvas, _numbers[core], 0, 0, .16);
  }

  void _sites(Canvas canvas, WorkloadFrame frame) {
    for (int i = 0; i < coreSites.length; i++) {
      final site = coreSites[i];
      final core = site.core;
      canvas.save();
      canvas.translate(siteX(site), siteZ(site));
      if (core == null) {
        _rect(canvas, _tile, panel);
        canvas.drawPath(_cross, _edge);
      } else {
        final state = frame.cores[core];
        if (thermal) {
          _rect(canvas, _tile, _heatColor(core));
          _label(canvas, _numbers[core], 0, -.02, .21);
          _meterBar(
            canvas,
            -.15,
            .113,
            .30 * heatTrace.sample(clock, core),
            .04,
          );
        } else if (view == WorkloadView.cache) {
          final first = min(4, state.l1), second = min(4, state.l2);
          _rect(canvas, _left, ramp[first]);
          _rect(canvas, _right, ramp[second]);
          _meterBar(canvas, -.007, -.18, .014, .36);
          _meterBar(canvas, -.155, .145 - .072 * first, .12, .072 * first);
          _meterBar(canvas, .035, .145 - .072 * second, .12, .072 * second);
        } else if (live) {
          _threads(canvas, state, core);
        } else {
          _rect(canvas, _tile, _stateColor(state.activity));
          _activity(canvas, state.activity, .21);
          _label(canvas, _numbers[core], 0, .017, .209);
        }
      }
      if (selected == site) {
        canvas.drawRect(_tile, _outer);
        canvas.drawRect(_tile, _ring);
      } else {
        canvas.drawRect(_tile, _edge);
      }
      canvas.restore();
    }
  }

  void _link(Canvas canvas, int die, WorkloadFrame frame) {
    canvas.save();
    canvas.translate(dies[die].x, 0);
    _rect(canvas, _lane, thermal ? _heatColor(HeatTrace.fabric) : ink);
    for (int i = 0; i < 2; i++) {
      final count = i == 0 ? frame.requests[die] : frame.replies[die];
      final phase = clock.position - clock.index;
      for (int j = 0; j < count; j++) {
        final t = (phase + j / count) % 1;
        canvas.save();
        canvas.translate(
          i == 0 ? -.035 : .035,
          -.36 + .54 * (i == 0 ? t : 1 - t),
        );
        _rect(canvas, _packet, i == 0 ? sky : mint);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  Color backgroundColor() => panel;

  @override
  void render(Canvas canvas) {
    orbit.prepare(size.x, size.y, 0);
    mesh.draw(canvas, orbit);
    canvas.save();
    orbit.onPlane(canvas, -.014);
    canvas.drawPath(_routes, _tracePaint);
    canvas.drawPath(_pads, _paint..color = const Color(0xfff6ca75));
    canvas.restore();
    canvas.save();
    orbit.onPlane(canvas, .2);
    final frame = clock.frame;
    _rect(canvas, _io, panel);
    canvas.drawRect(_io, _edge);
    _rect(
      canvas,
      _bus,
      thermal
          ? _heatColor(HeatTrace.fabric)
          : frame.reads + frame.returns > 0
          ? active
          : idle,
    );
    _rect(
      canvas,
      _controller,
      thermal
          ? _heatColor(HeatTrace.controller)
          : frame.io > 0
          ? active
          : idle,
    );
    canvas.drawRect(_bus, _edge);
    canvas.drawRect(_controller, _edge);
    if (thermal) {
      _meterBar(
        canvas,
        -1.33,
        .544,
        2.66 * heatTrace.sample(clock, HeatTrace.fabric),
        .04,
      );
      _meterBar(
        canvas,
        -1.33,
        1.31,
        2.66 * heatTrace.sample(clock, HeatTrace.controller),
        .04,
      );
    } else if (frame.reads + frame.returns > 0) {
      _meterBar(canvas, -1.33, .544, 2.66, .025);
    }
    // One light per in-flight I/O service, up to twelve per side.
    for (int i = 0; !thermal && i < min(24, frame.io); i++) {
      canvas.save();
      canvas.translate((i.isEven ? -1 : 1) * (.52 + (i ~/ 2) * .072), .91);
      _rect(canvas, _meter, ink);
      canvas.restore();
    }
    _label(canvas, _labels[3], 0, .4, .204);
    _label(canvas, _labels[4], 0, .91, .2);
    _label(canvas, _labels[5], 0, 1.18, .18);
    for (int d = 0; d < 2; d++) {
      _link(canvas, d, frame);
      canvas.save();
      canvas.translate(dies[d].x, dies[d].z);
      _rect(canvas, _die, panel);
      canvas.drawRect(_die, _edge);
      _rect(canvas, _badge, sky);
      canvas.drawRect(_badge, _edge);
      _label(canvas, _labels[d], 0, -.86, .2);
      _label(canvas, _labels[2], -.64, 0, .19);
      // Six L3 contributions, in local core order, not physical banks.
      for (int c = 0; c < 6; c++) {
        canvas.save();
        canvas.translate(-.34 + c * .197, 0);
        _rect(
          canvas,
          _bank,
          thermal
              ? _heatColor(HeatTrace.l3 + d)
              : ramp[min(4, frame.cores[d * 6 + c].l3)],
        );
        canvas.drawRect(_bank, _edge);
        final amount = thermal
            ? heatTrace.sample(clock, HeatTrace.l3 + d)
            : min(4, frame.cores[d * 6 + c].l3) / 4;
        _meterBar(canvas, -.038, .09 - .18 * amount, .076, .18 * amount);
        canvas.restore();
      }
      canvas.restore();
    }
    _sites(canvas, frame);
    canvas.restore();
  }

  @override
  void onDispose() {
    mesh.dispose();
    for (final text in _numbers) {
      text.dispose();
    }
    for (final text in _labels) {
      text.dispose();
    }
    revision.dispose();
    super.onDispose();
  }
}
