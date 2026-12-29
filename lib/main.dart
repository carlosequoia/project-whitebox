import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'explorer/frame_report.dart';
import 'overlays/explorer_screen.dart';

Future<void> main() => launchExplorer();

Future<void> launchExplorer({bool refined = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  if (kProfileMode) reportFrameTimes();
  runApp(MyApp(refined: refined));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.refined = false});
  final bool refined;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CPU Explorer',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'JetBrains Mono',
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff1858de)),
    ),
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
              data: media.copyWith(size: size),
              child: navigator!,
            ),
          ),
        );
      },
    ),
    home: ExplorerScreen(refined: refined),
  );
}
