import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'explorer/frame_report.dart';
import 'audio/sound.dart';
import 'explorer/learning.dart';
import 'overlays/cpu_theme.dart';
import 'overlays/explorer_screen.dart';

Future<void> main() => launchExplorer();

Future<void> launchExplorer({bool refined = true}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  if (kProfileMode) {
    reportFrameTimes(label: refined ? 'Refined entry' : 'Canvas entry');
  }
  runApp(
    MyApp(refined: refined, learning: refined ? await Learning.read() : null),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.refined = true, this.learning});
  final Learning? learning;
  final bool refined;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _routes = SoundRoutes();
  bool _reduceMotion = false;
  void _setReducedMotion(bool value) => setState(() => _reduceMotion = value);

  @override
  Widget build(BuildContext context) => SoundHost(
    child: MaterialApp(
      navigatorObservers: [_routes],
      title: 'CPU Explorer',
      debugShowCheckedModeBanner: false,
      theme: cpuTheme,
      // During a resize the view can briefly be as small as 1 × 1. Give the
      // toolbar and playback rows room without unmounting the active route.
      builder: (context, navigator) => LayoutBuilder(
        builder: (context, constraints) {
          final media = MediaQuery.of(context);
          final size = BoxConstraints(
            minWidth: 320 + media.padding.horizontal,
            minHeight: 480 + media.padding.vertical,
          ).constrain(constraints.biggest);
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox.fromSize(
              size: size,
              child: MediaQuery(
                data: media.copyWith(
                  size: size,
                  disableAnimations: media.disableAnimations || _reduceMotion,
                ),
                child: ExplorerMotion(
                  systemReduced: media.disableAnimations,
                  onChanged: _setReducedMotion,
                  child: navigator!,
                ),
              ),
            ),
          );
        },
      ),
      home: ExplorerScreen(refined: widget.refined, learning: widget.learning),
    ),
  );
}
