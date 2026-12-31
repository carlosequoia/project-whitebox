import 'dart:ui' show Color;

// Shared by the Flutter controls and the teaching diagrams drawn by Flame.
// Package materials, reflected light and etched silicon use their own colors.
const ink = Color(0xff1f2333);
const panel = Color(0xfff7f8fb);
const sky = Color(0xffbfd9f5);
const mint = Color(0xffc4ebd9);
const lavender = Color(0xffd9cff5);
const butter = Color(0xfff7e7a6);
const pink = Color(0xfff5c6cf);
const mono = 'JetBrains Mono';

/// Fixed, low-to-high teaching scales. The stops are shared by the Flutter
/// gradients and the Canvas lookup table. A value keeps its color when a
/// preset, playback position or viewport changes.
enum MetricScale {
  heat([
    Color(0xff559fff),
    Color(0xff53c7ff),
    Color(0xff5ce1e5),
    Color(0xffffed81),
    Color(0xffffd22c),
  ]),
  utilization([Color(0xffcfebff), Color(0xff65b0ff), Color(0xff1650aa)]),
  traffic([Color(0xffe0f5ff), Color(0xff66def0), Color(0xff28bebc)]),
  cache([Color(0xffecf9f3), Color(0xff91e4ae), Color(0xff24b6a4)]),
  power([Color(0xffffecb6), Color(0xffffb332), Color(0xffff761e)]),
  clock([Color(0xffeee4ff), Color(0xffbd83fa), Color(0xff7931d9)]),
  execution([Color(0xffdfd6fa), Color(0xffaf96ff), Color(0xff6946d6)]),
  gain([mint, Color(0xff65cfa1), Color(0xff12865c)]),
  loss([pink, Color(0xffed7a83), Color(0xffba2843)]);

  const MetricScale(this.colors);

  final List<Color> colors;

  // Sample once. The Flame loops can reuse the exact same Color objects for
  // all sites without allocating a lerped color for every frame.
  static final _samples = [
    for (final scale in values)
      List<Color>.generate(257, (i) {
        final stops = scale.colors;
        final position = i * (stops.length - 1) / 256;
        final left = position.floor();
        if (left == position) return stops[left];
        return Color.lerp(stops[left], stops[left + 1], position - left)!;
      }, growable: false),
  ];

  Color at(double fraction) {
    if (!fraction.isFinite) return panel;
    return _samples[index][(fraction.clamp(0.0, 1.0) * 256).round()];
  }
}
