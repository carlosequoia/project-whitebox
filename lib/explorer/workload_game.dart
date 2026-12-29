import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'camera.dart';
import 'data.dart';
import 'game_lifecycle.dart';
import 'heat_trace.dart';
import 'meshes.dart';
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

  static const active = Color(0xff1666e8),
      waiting = Color(0xffffb143),
      idle = Color(0xff496181),
      _navy = Color(0xff0e2444),
      _white = Color(0xffffffff),
      _mint = Color(0xff68ffdc);
  static const ramp = [
    Color(0xff314c70),
    Color(0xff1468ba),
    Color(0xff099fae),
    Color(0xff4fe2c2),
    Color(0xffffdc6a),
  ];
  static const heatRamp = [
    Color(0xff283975),
    Color(0xff286cd0),
    Color(0xff9545a5),
    Color(0xffdf4862),
    Color(0xffff983c),
    Color(0xffffe57a),
  ];
  static final _thermalColors = List.generate(101, (i) {
    final segment = min(4, i ~/ 20);
    return Color.lerp(
      heatRamp[segment],
      heatRamp[segment + 1],
      i / 20 - segment,
    )!;
  });
  Color _heatColor(int zone) =>
      _thermalColors[(heatTrace.sample(clock, zone) * 100).round()];
  final _vignette = Paint()
    ..shader = RadialGradient(
      colors: const [Color(0x00ffffff), Color(0x44051836)],
      radius: .68,
    ).createShader(_tile);
  final _routes = Path(), _pads = Path();
  final _tracePaint = Paint()
    ..color = const Color(0xff66b4a3)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .012;
  final _paint = Paint();
  final _ring = Paint()
    ..color = _white
    ..style = PaintingStyle.stroke
    ..strokeWidth = .028;
  static const _die = Rect.fromLTRB(-.87, -.61, .87, .61),
      _tile = Rect.fromLTRB(-.19, -.18, .19, .18),
      _left = Rect.fromLTRB(-.19, -.18, 0, .18),
      _right = Rect.fromLTRB(0, -.18, .19, .18),
      _bank = Rect.fromLTRB(-.064, -.115, .064, .115),
      _io = Rect.fromLTRB(-1.55, .05, 1.55, 1.55),
      _bus = Rect.fromLTRB(-1.43, .18, 1.43, .62),
      _controller = Rect.fromLTRB(-1.43, .73, 1.43, 1.39),
      _lane = Rect.fromLTRB(-.072, -.36, .072, .18),
      _pulse = Rect.fromLTRB(-.041, .126, .041, .158),
      _meter = Rect.fromLTRB(-.021, -.044, .021, .044),
      _packet = Rect.fromLTRB(-.028, -.054, .028, .054);
  final _cross = Path()
    ..moveTo(-.08, -.08)
    ..lineTo(.08, .08)
    ..moveTo(-.08, .08)
    ..lineTo(.08, -.08);
  final _disabled = Paint()
    ..color = const Color(0xffa6b8d0)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .024;

  static TextPainter _text(String text, [Color color = _white]) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'JetBrains Mono',
        fontWeight: FontWeight.bold,
        fontSize: 32,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final _numbers = [
    for (final color in [_white, _navy])
      for (var i = 1; i <= 12; i++) _text('$i', color),
  ];
  final _labels = [
    _text(dies[0].name),
    _text(dies[1].name),
    _text('L3'),
    _text('Infinity Fabric'),
    _text('I/O die'),
    _text('Memory controller', _mint),
    _text('Infinity Fabric', _navy),
    _text('I/O die', _navy),
    _text('Memory controller', _navy),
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

  static const _thread = Rect.fromLTRB(-.088, -.18, .088, .18),
      _bar = Rect.fromLTRB(-.08, .123, .08, .16),
      _tag = Rect.fromLTRB(-.107, -.085, .107, .085);

  void _threads(Canvas canvas, CoreTick state, int core) {
    final phase = clock.position - clock.index;
    for (int i = 0; i < 2; i++) {
      final thread = state.threads[i];
      canvas.save();
      canvas.translate(i == 0 ? -.097 : .097, 0);
      _rect(canvas, _thread, switch (thread.activity) {
        Activity.active => active,
        Activity.idle => idle,
        _ => waiting,
      });
      _rect(canvas, _bar, ramp[min(4, i == 0 ? state.l1 : state.l2)]);
      if (thread.activity == Activity.active) {
        canvas.translate((phase - .5) * .08, -.275);
        _rect(canvas, _pulse, _mint);
      }
      canvas.restore();
    }
    _rect(canvas, _tag, _navy);
    _label(canvas, _numbers[core], 0, 0, .148);
  }

  void _sites(Canvas canvas, WorkloadFrame frame) {
    for (int i = 0; i < coreSites.length; i++) {
      final site = coreSites[i];
      final core = site.core;
      canvas.save();
      canvas.translate(siteX(site), siteZ(site));
      if (core == null) {
        _rect(canvas, _tile, const Color(0xff233750));
        canvas.drawPath(_cross, _disabled);
      } else {
        final state = frame.cores[core];
        if (thermal) {
          _rect(canvas, _tile, _heatColor(core));
          canvas.drawRect(_tile, _vignette);
          final bright = heatTrace.sample(clock, core) >= .65;
          _label(canvas, _numbers[core + (bright ? 12 : 0)], 0, 0, .214);
        } else if (view == WorkloadView.cache) {
          _rect(canvas, _left, ramp[min(4, state.l1)]);
          _rect(canvas, _right, ramp[min(4, state.l2)]);
        } else if (live) {
          _threads(canvas, state, core);
        } else {
          final color = switch (state.activity) {
            Activity.active => active,
            Activity.idle => idle,
            _ => waiting,
          };
          _rect(canvas, _tile, color);
          if (state.activity == Activity.active) {
            canvas.save();
            canvas.translate((clock.position - clock.index - .5) * .28, 0);
            _rect(canvas, _pulse, _mint);
            canvas.restore();
          }
          _label(
            canvas,
            _numbers[core + (color == waiting ? 12 : 0)],
            0,
            0,
            .214,
          );
        }
      }
      if (selected == site) canvas.drawRect(_tile, _ring);
      canvas.restore();
    }
  }

  void _link(Canvas canvas, int die, WorkloadFrame frame) {
    canvas.save();
    canvas.translate(dies[die].x, 0);
    _rect(canvas, _lane, thermal ? _heatColor(HeatTrace.fabric) : _navy);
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
        _rect(canvas, _packet, i == 0 ? waiting : _mint);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  Color backgroundColor() => _white;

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
    _rect(canvas, _io, _navy);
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
          ? const Color(0xff006e73)
          : const Color(0xff1e395c),
    );
    // One light per in-flight I/O service, up to twelve per side.
    for (int i = 0; !thermal && i < min(24, frame.io); i++) {
      canvas.save();
      canvas.translate((i.isEven ? -1 : 1) * (.52 + (i ~/ 2) * .072), .91);
      _rect(canvas, _meter, _mint);
      canvas.restore();
    }
    final brightBus =
        thermal && heatTrace.sample(clock, HeatTrace.fabric) >= .65;
    final brightIO =
        thermal && heatTrace.sample(clock, HeatTrace.controller) >= .65;
    _label(canvas, _labels[brightBus ? 6 : 3], 0, .4, .204);
    _label(canvas, _labels[brightIO ? 7 : 4], 0, .91, .2);
    _label(
      canvas,
      _labels[brightIO
          ? 8
          : thermal
          ? 9
          : 5],
      0,
      1.2,
      .19,
    );
    for (int d = 0; d < 2; d++) {
      _link(canvas, d, frame);
      canvas.save();
      canvas.translate(dies[d].x, dies[d].z);
      _rect(canvas, _die, _navy);
      _label(canvas, _labels[d], 0, -.87, .218);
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
