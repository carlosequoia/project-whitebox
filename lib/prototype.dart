import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'explorer/frame_report.dart';
import 'overlays/comparison_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  if (kProfileMode) reportFrameTimes();
  runApp(
    MaterialApp(
      title: 'CPU Explorer · Render lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'JetBrains Mono',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff165be3)),
      ),
      home: const ComparisonScreen(),
    ),
  );
}
