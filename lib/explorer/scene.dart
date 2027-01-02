import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:flame/game.dart';

import 'camera.dart';
import '../audio/sound.dart';
import 'core_trace.dart';
import 'data.dart';
import 'labels.dart';
import 'flow.dart';
import 'game_lifecycle.dart';
import 'meshes.dart';
import 'refined_package.dart';

class ExplorerScene extends Game with GameLifecycle {
  ExplorerScene({this.refined = false, this.loadFinish = PackageFinish.load});
  final bool refined;
  final Future<PackageFinish> Function() loadFinish;
  PackageFinish? _finish;
  static const defaultLight = .63;
  double light = defaultLight;
  double _angle = defaultLight;
  double get lightAngle => _angle;

  void aimLight(double value) {
    light = value.clamp(-pi, pi);
    spinning = false;
    changed.value++;
  }

  void _illuminate(Mesh target) {
    if (target is SiliconMesh) {
      target.coated = refined;
      target.lightOffset = _angle - defaultLight;
    }
  }

  bool _disposed = false;
  double _density = 1;
  set pixelRatio(double value) {
    _density = value;
    _finish?.pixelRatio = value;
  }

  @override
  Future<void> onLoad() async {
    if (!refined) return;
    final setup = kProfileMode ? (Stopwatch()..start()) : null;
    try {
      final finish = await loadFinish();
      if (_disposed) {
        finish.dispose();
        return;
      }
      _finish = finish
        ..light = _angle
        ..pixelRatio = _density
        ..bounds = Rect.fromLTWH(0, 0, size.x, size.y);
      _useFinish();
      if (setup != null) {
        setup.stop();
        final atlas = finish.atlas;
        debugPrint(
          'CPU Explorer • refined Dart setup ${setup.elapsedMicroseconds} us '
          '• GLB ${finish.model.byteLength} bytes • atlas ${atlas.width}×${atlas.height} '
          '• RGBA8 estimate ${atlas.width * atlas.height * 4} bytes',
        );
      }
    } catch (error) {
      debugPrint('Continuing with Canvas package: $error');
    }
  }

  // A return can already be drawing the Canvas package when the shader
  // becomes ready. Keep that mesh until the handoff has finished.
  void _useFinish() {
    final finish = _finish;
    if (finish == null ||
        _disposed ||
        inFlight ||
        level != Level.package ||
        _mesh is RefinedPackage ||
        (_mesh != null && _mesh is! PackageMesh)) {
      return;
    }
    _mesh?.dispose();
    _mesh = RefinedPackage(finish)
      ..spread = _spread * _spread * (3 - 2 * _spread);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    final scale = orbit.resizeViewport(size.x, size.y);
    if (scale != 1) {
      _targetX *= scale;
      _targetY *= scale;
      final departing = _flight?.saved;
      if (departing != null) {
        departing.panX *= scale;
        departing.panY *= scale;
      }
    }
    final finish = _finish;
    if (finish != null &&
        (finish.bounds.width != size.x || finish.bounds.height != size.y)) {
      finish.bounds = Rect.fromLTWH(0, 0, size.x, size.y);
    }
  }

  final orbit = OrbitCamera();
  Labels labels = Labels(packageParts);
  // A successful shader load needs no Canvas package geometry.
  Mesh? _mesh;
  Mesh get mesh => _mesh ??= packageMesh();
  final _shadow = Paint()
    ..color = const Color(0x3323374c)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
  Rect _oval = Rect.zero;
  double _radius = 0;
  int touches = 0;
  double _time = 0;
  double _idleLift = 1;
  bool spinning = true;
  bool reducedMotion = false;
  final changed = ValueNotifier(0);
  final trail = <Part>[];
  // Capture the overview before the first focus zoom, not the zoomed pose
  // visible when Explore is pressed. Switching selections keeps that overview.
  final _parents = <({Part anchor, _View view})>[];
  _View? _overview;
  Level get level => trail.isEmpty ? Level.package : trail.last.inside!;
  static final _layers = [packageParts[0], ...dies, packageParts[1]];
  bool expanded = false;
  double _spread = 0;
  List<Part> get parts =>
      expanded && level == Level.package ? _layers : partsFor(level);
  _LevelFlight? _flight;
  void _endFlight() {
    if (_flight == null) return;
    _flight?.previous.dispose();
    _flight = null;
    _useFinish();
  }

  bool get inFlight => _flight != null;
  int? unit;
  String? get focusTitle {
    final part = selected;
    if (part == null || unit == null) return part?.name;
    return '${part.unitName(unit!)} of ${part.repeat}';
  }

  void _focus(Part? part, [int? index]) {
    selected = part;
    unit = index;
    final current = mesh;
    if (current is SiliconMesh) current.focus(part, index);
  }

  Part? selected;
  final _projected = Float32List(2);
  double _remaining = 0, _duration = 0;
  void _easeFor(double duration) {
    _remaining = _duration = duration;
  }

  double _targetZoom = 1,
      _targetPitch = 0,
      _targetYaw = 0,
      _targetX = 0,
      _targetY = 0;

  FlowTrace? flow;
  CoreTrace? trace;
  ({_View view, _View? overview, Part? part, int? unit, CoreTrace? trace})?
  _inspection;

  /// Recreate the real ancestry for a shortcut from the activity map.
  /// Neither the map nor its camera is reused as a parent pose.
  void openSite(int die, int site) {
    if (level != Level.package ||
        die < 0 ||
        die >= dies.length ||
        dies[die].inside != Level.ccd ||
        site < 0 ||
        site >= ccdParts.length ||
        ccdParts[site].inside != Level.core) {
      throw ArgumentError('Expected an enabled compute site on a new package');
    }
    for (final part in [packageParts.first, dies[die], ccdParts[site]]) {
      _focus(part);
      _descend();
    }
  }

  void startTrace({bool load = false}) {
    if (!refined || flow != null || level == Level.io || selected != null) {
      return;
    }
    // Keep real parent views for Back, even from the package shortcut.
    while (level != Level.core) {
      final anchor = partsFor(level).firstWhere((p) => p.inside != null);
      _focus(anchor);
      _descend();
    }
    trace = CoreTrace(load: load);
    sound.play(Cue.fetch);
    spinning = false;
    _markTrace();
  }

  void _markTrace() {
    final part = trace?.current.part;
    (mesh as SiliconMesh).focus(part, (part?.repeat ?? 1) > 1 ? 0 : null);
    changed.value++;
  }

  void seekTrace(int step) {
    trace!.seek(step);
    _traceCue();
    _markTrace();
  }

  void playTrace() {
    trace!.toggle();
    if (trace!.playing) _traceCue();
    _markTrace();
  }

  void _traceCue() {
    final route = trace!;
    const add = [
      Cue.fetch,
      Cue.decode,
      Cue.execute,
      Cue.execute,
      Cue.writeback,
      Cue.retire,
    ];
    const load = [
      Cue.fetch,
      Cue.decode,
      Cue.execute,
      Cue.execute,
      Cue.fetch,
      Cue.miss,
      Cue.l2,
      Cue.fabric,
      Cue.writeback,
      Cue.retire,
    ];
    sound.play((route.load ? load : add)[route.index], automatic: true);
  }

  void _setLayers(bool visible) {
    expanded = visible;
    labels.dispose();
    labels = Labels(parts);
  }

  void toggleLayers() {
    if (flow != null) return;
    _endFlight();
    _overview = null;
    _setLayers(!expanded);
    sound.play(expanded ? Cue.expand : Cue.lock);
    _focus(null);
    spinning = false;
    final package = level == Level.package;
    _targetZoom = expanded ? (package ? .84 : 1.04) : (package ? 1 : 1.13);
    _targetPitch = expanded ? (package ? .385 : .34) : (package ? .77 : 1.12);
    _targetYaw = expanded ? -.16 : (package ? -.58 : -.21);
    _targetX = _targetY = 0;
    _easeFor(.65);
    changed.value++;
  }

  void showFlow(bool visible) {
    if (visible == (flow != null)) return;
    sound.play(visible ? Cue.open : Cue.close);
    if (visible) {
      // The cache-miss board has its own camera. Leave the model bookmark
      // intact even when Reset View is used on that board.
      if (trace?.playing ?? false) trace!.toggle();
      _inspection = (
        view: _View(this, destination: _remaining > 0),
        overview: _overview,
        part: selected,
        unit: unit,
        trace: trace,
      );
      trace = null;
      flow = FlowTrace();
      reset();
      return;
    }
    flow!.dispose();
    flow = null;
    final saved = _inspection!;
    _inspection = null;
    if (expanded != saved.view.expanded) _setLayers(saved.view.expanded);
    _resetPose(saved.view);
    _overview = saved.overview;
    _focus(saved.part, saved.unit);
    trace = saved.trace;
    if (trace != null) return _markTrace();
    changed.value++;
  }

  bool _fitBoard = true;

  void _followStep() {
    _fitBoard = true;
    final index = flow!.step;
    _targetYaw = 0;
    _targetPitch = 1.41;
    _targetZoom = .925;
    final span = min(size.x, size.y);
    _targetX = -FlowTrace.x(index) * span * .034;
    // Keep the opposite row visible even on a short or square viewport.
    final margin = (size.y - span) * .5 + span * .016;
    _targetY =
        (-FlowTrace.z(index) * span * .024).clamp(-margin, margin) -
        span * .016;
    _easeFor(.55);
  }

  void togglePlay() {
    flow!.toggle();
    if (flow!.playing) _stageCue();
    if (flow!.playing) _followStep();
    changed.value++;
  }

  void nextStep() => selectStep((flow!.step + 1) % stages.length);

  void selectStep(int index) {
    flow!.seek(index);
    _stageCue();
    _followStep();
    changed.value++;
  }

  void _stageCue() {
    const stages = [
      Cue.ram,
      Cue.fabric,
      Cue.fabric,
      Cue.l3,
      Cue.l2,
      Cue.l1,
      Cue.decode,
      Cue.execute,
      Cue.writeback,
    ];
    sound.play(stages[flow!.step], automatic: true);
  }

  void changeSpeed() {
    sound.play(Cue.toggle);
    final trace = flow!;
    trace.speed = trace.speed == 2 ? .5 : trace.speed * 2;
    changed.value++;
  }

  void tap(Offset point) {
    final trace = flow;
    if (trace != null) {
      final name = trace.mesh.pick(point.dx, point.dy);
      final i = stages.indexWhere((s) => s.$1 == name);
      if (i >= 0) {
        selectStep(i);
      }
      return;
    }
    final tag = inFlight ? null : labels.pick(point);
    final route = this.trace;
    if (route != null) {
      if (inFlight) return;
      final name =
          (tag == route.current.part ? tag?.name : null) ??
          mesh.pick(point.dx, point.dy);
      // Pause the visit the user actually tapped. A second tap while
      // paused can then advance to a later visit to the same block.
      if (route.playing && name != null && route.current.part?.name == name) {
        playTrace();
        return;
      }
      for (int i = 1; i <= route.steps.length; i++) {
        final step = (route.index + i) % route.steps.length;
        if (name != null && route.steps[step].part?.name == name) {
          seekTrace(step);
          break;
        }
      }
      return;
    }
    if (tag != null) {
      select(tag, index: tag == selected ? unit : null);
      return;
    }
    final name = mesh.pick(point.dx, point.dy);
    for (final p in parts) {
      if (name == p.name) {
        final current = mesh;
        final index = p.repeat > 1 && current is SiliconMesh
            ? current.unitAt(p, point)
            : null;
        select(p, index: index);
        return;
      }
    }
    if (selected != null) {
      back();
    } else {
      reset();
    }
  }

  void select(Part part, {int? index}) {
    sound.play(part == packageParts.last ? Cue.relay : Cue.select);
    _endFlight();
    if (expanded && level == Level.package && dies.contains(part)) {
      _parents.add((anchor: part, view: _View(this)));
      trail.add(packageParts.first);
      _loadLevel(part);
    }
    _overview ??= _View(this);
    if (expanded) _setLayers(false);
    _focus(part, index);
    spinning = false;
    _targetPitch = part == packageParts.last ? -1.12 : 1.15;
    _targetYaw = -.19;
    _targetZoom = level == Level.package
        ? 1.16
        : index != null
        ? 2.65
        : level == Level.core
        ? 1.92
        : 1.48;
    final target = OrbitCamera()
      ..pitch = _targetPitch
      ..yaw = _targetYaw
      ..zoom = _targetZoom
      ..prepare(size.x, size.y, 0);
    final package = mesh;
    final contact = package is PackageMesh && part == packageParts.last
        ? package.contactAnchor
        : null;
    target.project(
      index == null ? contact ?? part.x : SiliconMesh.unitX(part, index),
      level == Level.package ? 0 : .194,
      contact ?? part.z,
      _projected,
      0,
    );
    _targetX = size.x / 2 - _projected[0];
    _targetY = size.y / 2 - _projected[1];
    _easeFor(.46);
    changed.value++;
  }

  void enter() {
    if (selected?.inside == null) return;
    sound.play(switch (selected!.inside) {
      Level.dies => Cue.lift,
      Level.core => Cue.core,
      _ => Cue.ccd,
    });
    _descend();
  }

  void _descend() {
    final part = selected;
    if (part == null || part.inside == null) return;
    _parents.add((anchor: part, view: _overview ?? _View(this)));
    trail.add(part);
    _loadLevel(part);
  }

  void back() {
    if (flow == null && (_overview != null || trace != null)) {
      sound.play(Cue.close);
    }
    if (trace != null) {
      trace = null;
      _markTrace();
      return;
    }
    if (flow != null) {
      showFlow(false);
      return;
    }
    final previous = _overview;
    if (previous != null) {
      _endFlight();
      _overview = null;
      _focus(null);
      if (expanded != previous.expanded) _setLayers(previous.expanded);
      final scale = orbit.scaleFrom(previous.span);
      _targetX = previous.x * scale;
      _targetY = previous.y * scale;
      _targetZoom = previous.zoom;
      _targetPitch = previous.pitch;
      _targetYaw = previous.yaw;
      spinning = previous.spinning;
      _easeFor(.46);
      changed.value++;
      return;
    }
    if (trail.isNotEmpty) _returnTo(trail.length - 1);
  }

  void goTo(int index) {
    if (index == trail.length) {
      if (selected != null) {
        back();
      } else {
        reset();
      }
      return;
    }
    // The explicit Package breadcrumb still reassembles the lid. Back
    // retraces a shortcut through a die in the exploded package.
    _returnTo(index, assemble: index == 0 && _parents.first.view.expanded);
  }

  void _returnTo(int index, {bool assemble = false}) {
    sound.play(index == 0 ? Cue.lock : Cue.close);
    final parent = _parents[index];
    trail.removeRange(index, trail.length);
    _parents.removeRange(index, _parents.length);
    _loadLevel(
      assemble ? packageParts.first : parent.anchor,
      reverse: true,
      restore: assemble ? null : parent.view,
    );
  }

  void _loadLevel(Part anchor, {bool reverse = false, _View? restore}) {
    trace = null;
    _endFlight();
    final outgoing = _LevelFlight(mesh, orbit, anchor, reverse);
    _mesh = level == Level.package && _finish != null
        ? RefinedPackage(_finish!)
        : modelFor(level);
    expanded = restore?.expanded ?? false;
    labels.dispose();
    labels = Labels(parts);
    _resetPose(restore);
    _flight = outgoing;
    changed.value++;
  }

  @override
  void onDispose() {
    _disposed = true;
    _finish?.dispose();
    _endFlight();
    _mesh?.dispose();
    labels.dispose();
    flow?.dispose();
    changed.dispose();
    super.onDispose();
  }

  @override
  Color backgroundColor() => const Color(0xffffffff);

  void reset() {
    if (flow == null) sound.play(Cue.reset);
    _endFlight();
    if (expanded) _setLayers(false);
    _resetPose(null);
    if (trace != null) return _markTrace();
    changed.value++;
  }

  void _resetPose(_View? restore) {
    _overview = null;
    _remaining = 0;
    _focus(null);
    _spread = expanded ? 1 : 0;
    mesh.spread = _spread;
    if (restore != null) {
      final scale = orbit.scaleFrom(restore.span);
      orbit
        ..zoom = restore.zoom
        ..yaw = restore.yaw
        ..pitch = restore.pitch
        ..panX = restore.x * scale
        ..panY = restore.y * scale;
      spinning = restore.spinning;
      return;
    }
    orbit.reset();
    spinning = level == Level.package;
    if (!spinning) {
      orbit.zoom = 1.13;
      orbit.pitch = 1.12;
      orbit.yaw = -.21;
    }
    if (flow != null) {
      spinning = false;
      orbit.yaw = 0;
      orbit.pitch = 1.41;
      orbit.zoom = .90;
    }
    if (flow != null) _followStep();
  }

  void move(double dx, double dy, double factor, bool pan) {
    _endFlight();
    _remaining = 0;
    spinning = false;
    final previousZoom = orbit.zoom;
    orbit.zoom = (previousZoom * factor).clamp(.65, 2.8);
    if ((orbit.zoom - previousZoom).abs() > .01) {
      sound.play(Cue.focus, automatic: true, strength: .55);
    }
    if (pan) {
      _fitBoard = false;
      // Keep the point at the center of the view fixed as magnification
      // changes. A selected part may already require more than 43% pan.
      final ratio = orbit.zoom / previousZoom;
      final limit = max(.43, orbit.zoom * .33);
      orbit.panX = (orbit.panX * ratio + dx).clamp(
        -size.x * limit,
        size.x * limit,
      );
      orbit.panY = (orbit.panY * ratio + dy).clamp(
        -size.y * limit,
        size.y * limit,
      );
    } else {
      orbit.yaw += dx * .009;
      orbit.pitch = (orbit.pitch - dy * .009).clamp(
        expanded
            ? .32
            : flow == null
            ? -1.53
            : 1.05,
        expanded ? .7 : 1.53,
      );
    }
  }

  @override
  void update(double dt) {
    if (refined) {
      final delta = (light - _angle + pi) % (2 * pi) - pi;
      _angle = reducedMotion || delta.abs() < .0001
          ? light
          : _angle + delta * (1 - exp(-dt * 17));
      _finish?.light = _angle;
      _illuminate(mesh);
      if (_flight != null) _illuminate(_flight!.previous);
    }
    if (flow?.tick(dt, reducedMotion: reducedMotion) ?? false) {
      _stageCue();
      _followStep();
      changed.value++;
    }
    if (touches > 0) return;
    if (!inFlight && (trace?.tick(dt) ?? false)) {
      _traceCue();
      _markTrace();
    }
    if (!reducedMotion) _time += dt;
    // Ease the decorative lift away during inspection. Otherwise the lid
    // can repeatedly cross a label cutoff while the camera is stationary.
    _idleLift = reducedMotion
        ? 0
        : (_idleLift + (spinning ? dt : -dt) / .3).clamp(0.0, 1.0);
    // Explicit simulation playback stays on its own clock. Only the
    // automatic camera, layer transitions and ambient motion are reduced.
    final motionDt = reducedMotion ? max(1.0, dt) : dt;
    mesh.signalTime = _time;
    final flight = _flight;
    if (flight != null) {
      flight.previous.signalTime = _time;
      if (flight.advance(motionDt)) _endFlight();
    }
    if (!reducedMotion && spinning && flight == null && _remaining == 0) {
      orbit.yaw += dt * .085;
    }
    final target = expanded ? 1.0 : 0.0;
    if (_spread != target) {
      _spread = (_spread + (expanded ? 1 : -1) * motionDt / .65).clamp(
        0.0,
        1.0,
      );
      mesh.spread = _spread * _spread * (3 - 2 * _spread);
    }
    if (_remaining > 0) {
      // A ratio of the remaining distances keeps the motion independent
      // of frame rate, including when a new target interrupts a flight.
      final left = _remaining / _duration;
      final next = max(0.0, _remaining - motionDt) / _duration;
      final t = 1 - _smooth(next) / _smooth(left);
      orbit.panX += (_targetX - orbit.panX) * t;
      orbit.panY += (_targetY - orbit.panY) * t;
      orbit.pitch += (_targetPitch - orbit.pitch) * t;
      orbit.yaw += ((_targetYaw - orbit.yaw + pi) % (2 * pi) - pi) * t;
      orbit.zoom += (_targetZoom - orbit.zoom) * t;
      _remaining = max(0, _remaining - motionDt);
    }
  }

  @override
  void render(Canvas canvas) {
    final span = min(size.x, size.y);
    final bob = _idleLift == 0 || flow != null
        ? 0.0
        : sin(_time * 1.55) * span * .012 * _smooth(_idleLift);
    orbit.prepare(size.x, size.y, bob);
    if (flow != null) {
      final fit = orbit.fitBoard(size.x, size.y, refit: _fitBoard);
      flow!.draw(canvas, orbit, span * fit);
      return;
    }
    if (mesh is! RefinedPackage || orbit.pitch < .1) {
      canvas.save();
      canvas.translate(
        size.x / 2 + orbit.panX,
        size.y / 2 +
            orbit.panY +
            span *
                (.105 + .26 * sin(orbit.pitch).abs() + .27 * _spread) *
                orbit.zoom,
      );
      final radius = span * orbit.zoom;
      if (_radius != radius) {
        _radius = radius;
        _oval = Rect.fromLTRB(
          -radius * .31,
          -radius * .038,
          radius * .31,
          radius * .038,
        );
      }
      canvas.drawOval(_oval, _shadow);
      canvas.restore();
    }
    final flight = _flight;
    if (flight != null) {
      flight.draw(canvas, mesh, orbit, size.x, size.y, bob);
      return;
    }
    mesh.draw(canvas, orbit);
    final route = trace;
    if (route != null) {
      route.draw(canvas, orbit, mesh.surface);
      final part = route.current.part;
      if (part != null) {
        labels.draw(
          canvas,
          orbit,
          mesh,
          size.x,
          size.y,
          part,
          part.repeat > 1 ? 0 : null,
        );
      }
      return;
    }
    labels.draw(canvas, orbit, mesh, size.x, size.y, selected, unit);
  }
}

// Zero velocity and acceleration at both ends of the guided move.
double _smooth(double x) => x * x * x * (10 + x * (6 * x - 15));

class _View {
  _View(ExplorerScene scene, {bool destination = false})
    : span = scene.orbit.viewportSpan,
      zoom = destination ? scene._targetZoom : scene.orbit.zoom,
      yaw = destination ? scene._targetYaw : scene.orbit.yaw,
      pitch = destination ? scene._targetPitch : scene.orbit.pitch,
      x = destination ? scene._targetX : scene.orbit.panX,
      y = destination ? scene._targetY : scene.orbit.panY,
      expanded = scene.expanded,
      spinning = scene.spinning;
  final double span, zoom, yaw, pitch, x, y;
  final bool expanded, spinning;
}

/// Keep the departing pose while a child opens from its parent's projected
/// footprint. Reversing the same motion makes Back land on the original site.
class _LevelFlight {
  _LevelFlight(this.previous, OrbitCamera from, this.anchor, this.reverse) {
    saved
      ..yaw = from.yaw
      ..pitch = from.pitch
      ..zoom = from.zoom
      ..panX = from.panX
      ..panY = from.panY;
  }
  final Mesh previous;
  final Part anchor;
  final bool reverse;
  final saved = OrbitCamera();
  final _fade = Paint();
  double _elapsed = 0;
  static final _wash = List.generate(
    101,
    (i) => Color.fromARGB((255 * i / 100).round(), 255, 255, 255),
  );

  bool advance(double dt) {
    _elapsed += dt / .48;
    return _elapsed >= 1;
  }

  void draw(
    Canvas canvas,
    Mesh current,
    OrbitCamera orbit,
    double width,
    double height,
    double bob,
  ) {
    saved.prepare(width, height, bob);
    final parent = reverse ? current : previous;
    final outer = reverse ? orbit : saved;
    final child = reverse ? previous : current;
    final inner = reverse ? saved : orbit;
    final u = reverse ? 1 - _elapsed : _elapsed;
    // Reserve the last 72 ms of a return for swapping detail at exactly
    // the preview size. Blending while moving would show two sets of edges.
    const handoff = .15;
    final motion = max(0.0, (u - handoff) / (1 - handoff));
    final t = _smooth(motion);
    if (t < 1) parent.draw(canvas, outer);
    canvas.drawColor(_wash[(100 * t).round()], BlendMode.srcOver);
    if (u <= 0) return;
    final y = parent is PackageMesh
        ? (anchor == packageParts.first
              ? .47 + parent.lidLift
              : .194 + parent.dieLift)
        : parent.surface;
    // A direct tap on an exposed die opens the entire delidded board.
    // Align all three GLB footprints before zooming toward the selected die.
    final exposed = parent is RefinedPackage && dies.contains(anchor);
    inner.frameFrom(
      outer,
      exposed ? 0 : anchor.x,
      y,
      exposed ? 0 : anchor.z,
      exposed ? parent.dieScale : anchor.width / SiliconMesh.boardSize,
      exposed ? parent.dieScale : anchor.depth / SiliconMesh.boardSize,
      t,
    );
    // Dissolve the rim and fine routing into the matching preview only
    // during the handoff. Keep the board at its full footprint throughout.
    final blending = u < handoff;
    if (blending) {
      final fade = u / handoff;
      final alpha = fade * fade * (3 - 2 * fade);
      canvas.saveLayer(null, _fade..color = _wash[(alpha * 100).round()]);
    }
    child.draw(canvas, inner);
    if (blending) canvas.restore();
  }
}
