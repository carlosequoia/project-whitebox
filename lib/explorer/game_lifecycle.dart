import 'dart:ui' show AppLifecycleState;

import 'package:flame/game.dart';

/// A route can hold a game paused independently of app visibility. A resume
/// from the OS must not restart a scene underneath another screen.
mixin GameLifecycle on Game {
  bool _hidden = false;
  bool _held = false;

  void _syncPause() {
    final stop = _hidden || _held;
    if (super.paused != stop) super.paused = stop;
  }

  @override
  set paused(bool value) {
    _held = value;
    _syncPause();
  }

  @override
  void pauseEngine() => paused = true;

  @override
  void resumeEngine() => paused = false;

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    _hidden = state != AppLifecycleState.resumed;
    _syncPause();
  }
}
