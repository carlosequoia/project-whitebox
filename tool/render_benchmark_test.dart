// Run with flutter test --no-pub --dart-define=LAB_FIXED_POSE=true --reporter expanded tool/render_benchmark_test.dart
// This opt-in test times scene updates and recording Dart canvas commands.
// It excludes Flutter layout, rasterization, presentation and real input.
// Simulated dt keeps camera paths reproducible even on a busy test host.
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/camera.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/meshes.dart';
import 'package:game1_betabuild/explorer/prototype/comparison_game.dart';
import 'package:game1_betabuild/explorer/refined_package.dart';
import 'package:game1_betabuild/explorer/scene.dart';
import 'package:game1_betabuild/explorer/workload_game.dart';

const _warmup = 60, _samples = 900;
const _dt = 1 / 60;

void _record(String label, Game game, [void Function(int)? input]) {
  final samples = Float64List(_samples);
  final clock = Stopwatch();
  for (var i = -_warmup; i < _samples; i++) {
    clock
      ..reset()
      ..start();
    input?.call(i);
    game.update(_dt);
    final recorder = PictureRecorder();
    game.render(Canvas(recorder));
    recorder.endRecording().dispose();
    clock.stop();
    if (i >= 0) samples[i] = clock.elapsedTicks * 1e6 / clock.frequency;
  }
  samples.sort();
  String ms(double us) => (us / 1000).toStringAsFixed(4);
  final average = samples.reduce((a, b) => a + b) / _samples;
  final mid = _samples ~/ 2;
  final median = (samples[mid - 1] + samples[mid]) / 2;
  double percentile(int p) => samples[(_samples * p / 100).ceil() - 1];
  // No pass/fail timing threshold. The host and test runner affect the tail.
  // ignore: avoid_print
  print(
    'RECORD,$label,${ms(average)},${ms(median)},${ms(percentile(95))},${ms(percentile(99))},'
    '${samples.where((t) => t > 16667).length},${samples.where((t) => t > 20000).length}',
  );
}

// Observe a settled mesh separately so sampling never changes the timed loop.
// Picture sizes exclude referenced resources and any engine raster caches.
void _retainedPictures(Level level) {
  final camera = OrbitCamera()
    ..zoom = 1.13
    ..pitch = 1.12
    ..yaw = -.21
    ..prepare(390, 430, 0);
  final mesh = SiliconMesh(level, true);
  final created = Picture.onCreate;
  final pictures = <Picture>[];
  Picture.onCreate = (picture) {
    pictures.add(picture);
    created?.call(picture);
  };
  try {
    for (var i = 0; i < 3; i++) {
      final recorder = PictureRecorder();
      mesh.draw(Canvas(recorder), camera);
      recorder.endRecording().dispose();
    }
    final retained = pictures.where((p) => !p.debugDisposed);
    final bytes = retained.fold<int>(
      0,
      (total, p) => total + p.approximateBytesUsed,
    );
    // ignore: avoid_print
    print(
      'PICTURES,${level.name},retained,${retained.length},approximate bytes,$bytes',
    );
  } finally {
    Picture.onCreate = created;
    mesh.dispose();
  }
  expect(pictures.every((p) => p.debugDisposed), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('compare scene update and command recording at 390 x 430', () async {
    await (FontLoader('JetBrains Mono')
          ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-SemiBold.ttf')))
        .load();
    final viewport = Vector2(390, 430);
    final scene = ExplorerScene(refined: true)..onGameResize(viewport);
    addTearDown(scene.onDispose);
    final setup = Stopwatch()..start();
    await scene.onLoad();
    setup.stop();
    expect(scene.mesh, isA<RefinedPackage>());
    final finish = (scene.mesh as RefinedPackage).finish;
    // ignore: avoid_print
    print(
      'SETUP,refined Dart onLoad us,${setup.elapsedMicroseconds},GLB bytes,${finish.model.byteLength},atlas pixels,${finish.atlas.width}x${finish.atlas.height}',
    );
    // ignore: avoid_print
    print(
      'RECORD,case,mean_ms,median_ms,p95_ms,p99_ms,over_16667us,over_20000us',
    );
    scene.openSite(0, 0);
    scene.update(1);
    expect(scene.level, Level.core);
    expect(scene.spinning, isFalse);
    _record('core signals', scene);
    _record('core orbit', scene, (_) => scene.move(1, 0, 1, false));
    scene.reset();
    _record('core layers moving', scene, (i) {
      if (i % 40 == 0) scene.toggleLayers();
    });
    scene.reset();
    scene.toggleLayers();
    scene.update(1);
    _record('core layers still', scene);
    scene.goTo(2);
    scene.update(1);
    expect(scene.level, Level.ccd);
    expect(scene.spinning, isFalse);
    _record('CCD signals', scene);
    final live = WorkloadGame(live: true)..onGameResize(viewport);
    addTearDown(live.onDispose);
    _record('live rendering', live);
    // Match the comparison host, orientation, lighting and density. A shader
    // draw call says nothing about the fragment cost on a mobile GPU.
    final comparison = ComparisonGame()
      ..onGameResize(viewport)
      ..spinning = false
      ..touches = 1;
    addTearDown(comparison.onDispose);
    await comparison.onLoad();
    expect(comparison.error, isNull);
    for (final (label, shader, refine) in [
      ('canvas', false, false),
      ('shader', true, false),
      ('refined', true, true),
    ]) {
      comparison.compare(shader, refine: refine);
      _record(label, comparison);
    }
    for (final level in [Level.core, Level.ccd, Level.io, Level.dies]) {
      _retainedPictures(level);
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
