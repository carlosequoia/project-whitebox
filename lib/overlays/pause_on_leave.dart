import 'package:flutter/widgets.dart';

/// Pause user-facing playback so time spent outside the app cannot skip a
/// lesson step. Returning to the screen leaves the playback control visible.
mixin PauseOnLeave<T extends StatefulWidget> on State<T> {
  late final AppLifecycleListener _listener;

  void pausePlayback();

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) pausePlayback();
      },
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }
}
