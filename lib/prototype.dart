import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'explorer/frame_report.dart';
import 'overlays/comparison_screen.dart';
import 'overlays/cpu_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  if (kProfileMode) reportFrameTimes();
  runApp(
    MaterialApp(
      title: 'CPU Explorer · Render lab',
      debugShowCheckedModeBanner: false,
      theme: cpuTheme,
      home: const ComparisonScreen(),
    ),
  );
}
