import 'package:flutter/painting.dart';

import 'palette.dart';

/// Same diagram for the small 3D block and the interactive close-up.
/// Coordinates are in a 320 x 126 design space. The center 76 units hold
/// the animation, leaving two rows for annotations in the expanded view.
class StageAnimation {
  final _ink = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _path = Path();
  late Canvas c;
  late bool full;
  final _labels = <String, TextPainter>{
    for (final word in const [
      'DRAM bank',
      'Row buffer',
      '64 B',
      'DDR5',
      'Buffer',
      'Requests',
      'I/O die',
      'Fabric',
      'CCD',
      'Tags',
      'Shared L3',
      'Core',
      'L2 set',
      'L1i',
      'Line',
      'Fetch',
      'Bytes',
      'Decode',
      'Queue',
      'Ready',
      'ALU',
      'FPU',
      '2+3',
      '5',
      '4×2',
      '8',
      'Registers',
      'Retire',
      'A',
      'B',
      'C',
      'D',
      'Miss',

      'Offset',
      'L2',
    ])
      word: TextPainter(
        text: TextSpan(
          text: word,
          style: const TextStyle(
            fontFamily: mono,
            fontSize: 11,
            height: 1,
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
  };

  void _text(String word, double x, double y) {
    if (!full) return;
    final p = _labels[word]!;
    c.save();
    c.translate(x - p.width / 2, y - p.height / 2);
    p.paint(c, Offset.zero);
    c.restore();
  }

  void _box(double x, double y, double w, double h, Color color) {
    _path
      ..reset()
      ..moveTo(x, y)
      ..relativeLineTo(w, 0)
      ..relativeLineTo(0, h)
      ..relativeLineTo(-w, 0)
      ..close();
    c.drawPath(
      _path,
      _ink
        ..style = PaintingStyle.fill
        ..color = color,
    );
    c.drawPath(
      _path,
      _ink
        ..style = PaintingStyle.stroke
        ..color = ink
        ..strokeWidth = color == butter ? 2 : 1,
    );
    if (color == mint && w >= 8 && h >= 6) {
      _line(x + 2, y + h - 2, x + w - 2, y + 2, ink, width: 1);
    }
  }

  void _line(
    double x,
    double y,
    double u,
    double v,
    Color color, {
    double width = 2,
  }) {
    _path
      ..reset()
      ..moveTo(x, y)
      ..lineTo(u, v);
    c.drawPath(
      _path,
      _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = color == ink ? width : width + 1.5
        ..color = ink,
    );
    if (color != ink) {
      c.drawPath(
        _path,
        _ink
          ..color = color
          ..strokeWidth = width,
      );
    }
  }

  void _arrow(double x, double y, double end, Color color) {
    _line(x, y, end, y, color);
    final back = end - 6 * (end - x).sign;
    _line(back, y - 5, end, y, color);
    _line(back, y + 5, end, y, color);
  }

  void _dot(double x, double y, Color color, {double r = 5}) {
    c.save();
    c.translate(x, y);
    c.drawCircle(
      Offset.zero,
      r,
      _ink
        ..style = PaintingStyle.fill
        ..color = color,
    );
    c.drawCircle(
      Offset.zero,
      r,
      _ink
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    c.restore();
  }

  double _part(double t, int phase) => (3 * t - phase).clamp(0.0, 1.0);

  void draw(Canvas canvas, int step, double t, {bool expanded = false}) {
    c = canvas;
    full = expanded;
    final a = _part(t, 0), b = _part(t, 1), d = _part(t, 2);
    final packet = MetricScale.traffic.colors.last;
    switch (step) {
      case 0:
        _text('DRAM bank', 61, 13);
        _text('Row buffer', 170, 13);
        _text('64 B', 280, 13);
        _arrow(191, 63, 241, ink);
        for (int i = 0; i < 4; i++) {
          _box(250 + i * 15.0, 57, 12, 13, lavender);
        }
        for (int row = 0; row < 5; row++) {
          for (int col = 0; col < 8; col++) {
            _box(
              8 + col * 13.0,
              30 + row * 14.0,
              10,
              10,
              row == 2 && col < 8 * a ? mint : sky,
            );
          }
        }
        _arrow(115, 63, 147, ink);
        _dot(116 + 28 * a, 63, mint);
        for (int i = 0; i < 8; i++) {
          final y = 28 + 9.0 * i;
          final selected = i >= 2 && i < 6;
          _box(
            152,
            y,
            34,
            6,
            selected && b > (i - 2) * .16
                ? butter
                : a >= 1
                ? mint
                : sky,
          );
          if (selected && d > 0) {
            final f = (d * 1.7 - (i - 2) * .22).clamp(0.0, 1.0);
            _box(
              186 + f * (64 + (i - 2) * 15),
              y + (60 - y) * f,
              12,
              7,
              packet,
            );
          }
        }
        _text('DDR5', 278, 113);
      case 1:
        _text('DDR5', 37, 13);
        _text('Buffer', 144, 13);
        _text('Requests', 265, 13);
        for (int i = 0; i < 4; i++) {
          final y = 32 + 18.0 * i;
          _line(12, y + 4, 108, y + 4, sky);
          final f = (a * 1.65 - i * .20).clamp(0.0, 1.0);
          _box(115, y - 2, 60, 13, sky);
          _box(12 + 106 * f, y, 54, 9, packet);
          _box(227, y - 2, 76, 13, i == 2 && b > .5 ? mint : sky);
          _box(232, y + 1, 8 + i * 10.0, 6, lavender);
        }
        if (b > 0) _arrow(176, 72, 181 + 42 * b, mint);
        if (d > 0) {
          _line(272, 80, 272, 103, mint);
          _dot(272, 80 + 23 * d, packet);
        }
        _text('Fabric', 272, 116);
      case 2:
        _text('I/O die', 36, 13);
        _text('Fabric', 158, 13);
        _text('CCD', 285, 13);
        _box(10, 33, 50, 60, sky);
        _box(260, 33, 50, 60, sky);
        for (int i = 0; i < 3; i++) {
          final y = 40 + 19.0 * i;
          _arrow(62, y + 4, 255, ink);
          final f = (b * 1.5 - i * .24).clamp(0.0, 1.0);
          final x = 18 + f * 250;
          _box(x, y, 33, 9, a > i * .25 ? packet : lavender);
          _box(x, y, 7, 9, mint);
          if (d > 0) _line(267, y + 10, 267 + d * 33, y + 10, mint, width: 3);
        }
      case 3:
        _text('Tags', 37, 13);
        _text('Shared L3', 153, 13);
        _text('Core', 284, 13);
        for (int i = 0; i < 4; i++) {
          final y = 31 + 18.0 * i;
          _box(9, y, 52, 12, sky);
          _box(12, y + 3, 12 + 8.0 * i, 6, lavender);
          if (a < 1 && (a * 4).floor() == i) {
            _line(10, y + 13, 60, y + 13, butter, width: 3);
          }
          for (int j = 0; j < 5; j++) {
            _box(
              87 + j * 27.0,
              y,
              24,
              12,
              i == 3 && j == 4 && d >= 1 ? mint : sky,
            );
          }
        }
        if (a >= 1) {
          _box(13, 103, 46, 17, pink);
          _text('Miss', 36, 112);
        }
        _box(258, 36, 48, 54, sky);
        _text('L2', 282, 63);
        _arrow(67, 24, 261, ink);
        if (b > 0) _box(68 + 194 * b, 20, 18, 8, packet);
        if (d > 0) {
          _arrow(258, 92, 220, mint);
          _dot(259 - 49 * d, 92, mint);
        }
      case 4:
        _text('Line', 40, 13);
        _text('L2 set', 154, 13);
        _text('L1i', 282, 13);
        for (int row = 0; row < 4; row++) {
          for (int i = 0; i < 8; i++) {
            _box(
              95 + i * 15.0,
              31 + row * 18.0,
              12,
              11,
              row != 1
                  ? sky
                  : i < 8 * b
                  ? MetricScale.cache.at(b)
                  : lavender,
            );
          }
        }
        _arrow(12, 54, 90, ink);
        _box(13 + 55 * a, 49, 20, 10, packet);
        if (a >= 1) _line(95, 63, 211, 63, mint, width: 3);
        _arrow(216, 54, 263, ink);
        _box(269, 33, 34, 60, sky);
        if (d > 0) _box(215 + 60 * d, 49, 22, 10, packet);
      case 5:
        _text('L1i', 90, 13);
        _text('Offset', 198, 13);
        _text('Fetch', 275, 13);
        for (int i = 0; i < 16; i++) {
          final x = 10 + 20.0 * (i % 8), y = 36 + 29.0 * (i ~/ 8);
          _box(
            x,
            y,
            16,
            21,
            i >= 5 && i < 8 && b > .3
                ? butter
                : i < 16 * a
                ? mint
                : sky,
          );
        }
        if (b > 0) {
          _line(110, 29, 110 + 55 * b, 29, butter, width: 3);
        }
        _arrow(174, 47, 239, ink);
        for (int i = 0; i < 3; i++) {
          final f = (d * 1.5 - i * .24).clamp(0.0, 1.0);
          _box(249, 32 + i * 22.0, 55, 15, sky);
          if (d > 0) _box(176 + 76 * f, 40 + (i * 22 - 5) * f, 47, 9, butter);
        }
      case 6:
        _text('Bytes', 43, 13);
        _text('Decode', 151, 13);
        _text('Queue', 279, 13);
        for (int i = 0; i < 9; i++) {
          _box(
            7 + 9.0 * i,
            54,
            7,
            17,
            i >= 9 * a
                ? sky
                : i < 2
                ? mint
                : i < 6
                ? butter
                : ink,
          );
        }
        _arrow(91, 63, 121, ink);
        _box(126, 32, 49, 62, sky);
        for (int i = 0; i < 4; i++) {
          final y = 31 + 18.0 * i,
              color = i == 0
                  ? mint
                  : i == 3
                  ? ink
                  : butter;
          _line(175, 63, 225, y + 5, sky);
          _box(238, y, 66, 10, lavender);
          if (b > 0) {
            final f = (b * 1.55 - i * .18).clamp(0.0, 1.0);
            _box(
              142 + 69 * f + 40 * d,
              58 + (y - 58) * f,
              22 + 17 * d,
              10,
              color,
            );
          }
        }
      case 7:
        _text('Ready', 36, 13);
        _text('ALU', 163, 13);
        _text('FPU', 163, 113);
        for (int i = 0; i < 2; i++) {
          final y = 42 + 42.0 * i, color = i == 0 ? butter : mint;
          _box(8, y - 10, 52, 20, a > .25 ? color : sky);
          _arrow(61, y, 125, ink);
          _box(128, y - 15, 70, 30, MetricScale.execution.colors.first);
          if (b > 0) {
            _line(
              130,
              y + 12,
              130 + b * 66,
              y + 12,
              MetricScale.execution.at(b),
              width: 3,
            );
          }
          _text(i == 0 ? '2+3' : '4×2', 163, y);
          _arrow(201, y, 271, ink);
          _box(275, y - 12, 33, 24, lavender);
          if (b > 0) _dot(66 + 150 * b, y, color);
          if (d > 0) {
            _dot(216 + 49 * d, y, color);
            if (d > .45) _text(i == 0 ? '5' : '8', 291, y);
          }
        }
        if (d > .5) {
          _line(290, 29, 315, 29, butter);
          _line(315, 29, 315, 62, butter);
          _arrow(315, 62, 246, butter);
        }
      case 8:
        _text('Registers', 70, 13);
        _text('Retire', 246, 13);
        for (int i = 0; i < 4; i++) {
          final x = 13 + i * 78.0;
          final ready = t > const [.45, .12, .36, .52][i];
          final commit = (d * 4.6 - i).clamp(0.0, 1.0);
          _box(x, 33, 58, 18, ready ? mint : sky);
          _line(x + 29, 53, x + 29, 77, sky);
          if (commit > 0) _dot(x + 29, 53 + 24 * commit, butter);
          _box(x, 79, 58, 14, commit >= 1 ? butter : sky);
          _text(const ['A', 'B', 'C', 'D'][i], x + 29, 112);
        }
    }
  }

  void dispose() {
    for (final p in _labels.values) {
      p.dispose();
    }
  }
}
