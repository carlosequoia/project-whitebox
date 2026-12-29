import 'dart:ui';

import 'package:flutter/painting.dart';

import 'package_model.dart';

/// One offline material atlas. Top half is the etch mask, lower half
/// contains the carrier's solder traces, exposed lands and index triangle.
Image buildMaterials(PackageModel model) {
  const side = 768;
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final pen = Paint()..color = const Color(0xffffffff);
  void printLine(String line, double y, double size, double tracking) {
    final text = TextPainter(
      text: TextSpan(
        text: line,
        style: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontSize: size,
          letterSpacing: tracking,
          fontWeight: FontWeight.w600,
          color: const Color(0xffffffff),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset((side - text.width) / 2, y - text.height / 2));
    text.dispose();
  }

  printLine('RYZEN 9', 308, 86, 5);
  printLine('9900X', 424, 110, 9);
  canvas.drawRect(const Rect.fromLTWH(184, 364, 400, 3), pen);
  printLine('ZEN 5', 526, 34, 7);

  canvas.translate(side / 2, side * 1.5);
  canvas.scale(side / 4.5);
  canvas.drawRect(
    const Rect.fromLTRB(-2.25, -2.25, 2.25, 2.25),
    pen..color = const Color(0xff0d6955),
  );
  for (int i = 0; i < 4; i++) {
    canvas.rotate(1.57079632679);
    for (int j = -18; j <= 18; j++) {
      final x = j * .112;
      final path = Path()
        ..moveTo(x, 2.14)
        ..lineTo(x, 1.89)
        ..lineTo(x * .73, 1.41)
        ..lineTo(x * .73, 1.12);
      canvas.drawPath(
        path,
        pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = .018
          ..color = const Color(0xff20826b),
      );
      canvas.drawCircle(
        Offset(x, 2.14),
        .018,
        pen
          ..style = PaintingStyle.fill
          ..color = const Color(0xffe9b85a),
      );
    }
  }
  canvas.drawPath(
    Path()
      ..moveTo(-2.19, 2.19)
      ..lineTo(-1.99, 2.19)
      ..lineTo(-2.19, 1.99)
      ..close(),
    pen,
  );
  for (final die in model.parts.values) {
    if (die.material != 2) continue;
    final rect = Rect.fromCenter(
      center: Offset(die.center.x, die.center.z),
      width: die.radius.x * 2,
      height: die.radius.z * 2,
    );
    canvas.drawRect(rect, pen..color = const Color(0xff123f40));
    for (double x = rect.left + .08; x < rect.right - .04; x += .13) {
      for (double z = rect.top + .08; z < rect.bottom - .04; z += .13) {
        canvas.drawCircle(
          Offset(x, z),
          .023,
          pen..color = const Color(0xffedc16f),
        );
      }
    }
  }
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(side, side * 2);
  } finally {
    picture.dispose();
  }
}
