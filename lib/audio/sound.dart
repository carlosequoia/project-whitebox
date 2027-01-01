import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'device.dart' if (dart.library.js_interop) 'browser.dart';

enum Channel {
  interface('Interface', .6),
  explore('3D exploration', .72),
  simulation('Simulation', .65),
  learning('Lessons and challenges', .8),
  ambient('Workload ambience', .38);

  const Channel(this.label, this.initial);
  final String label;
  final double initial;
}

enum Cue {
  startup(Channel.interface, 'Power on'),
  tap(Channel.interface, 'Button'),
  toggle(Channel.interface, 'Switch'),
  open(Channel.interface, 'Open panel'),
  close(Channel.interface, 'Close panel'),
  reset(Channel.interface, 'Reset'),
  error(Channel.interface, 'Error'),
  select(Channel.explore, 'Select component'),
  focus(Channel.explore, 'Zoom'),
  relay(Channel.explore, 'Underside'),
  lift(Channel.explore, 'Lift spreader'),
  expand(Channel.explore, 'Explode layers'),
  lock(Channel.explore, 'Reassemble'),
  ccd(Channel.explore, 'Enter die'),
  core(Channel.explore, 'Enter core'),
  fetch(Channel.simulation, 'Fetch'),
  decode(Channel.simulation, 'Decode'),
  l1(Channel.simulation, 'L1 access'),
  l2(Channel.simulation, 'L2 access'),
  l3(Channel.simulation, 'L3 access'),
  miss(Channel.simulation, 'Cache miss'),
  ram(Channel.simulation, 'RAM access'),
  fabric(Channel.simulation, 'Data transfer'),
  invalidate(Channel.simulation, 'Invalidate cache line'),
  ack(Channel.simulation, 'Acknowledge invalidation'),
  wait(Channel.simulation, 'Wait for an issue slot'),
  execute(Channel.simulation, 'Execute'),
  writeback(Channel.simulation, 'Write back'),
  retire(Channel.simulation, 'Retire'),
  predict(Channel.simulation, 'Correct prediction'),
  flush(Channel.simulation, 'Misprediction and flush'),
  correct(Channel.learning, 'Correct answer'),
  retry(Channel.learning, 'Try again', clip: 'error'),
  complete(Channel.learning, 'Completed'),
  heat(Channel.ambient, 'Simulated heat'),
  pulse(Channel.ambient, 'Core activity');

  const Cue(this.channel, this.label, {this.clip});
  final Channel channel;
  final String label;
  final String? clip;
  String get asset => clip ?? name;
}

final sound = SoundBank();

class SoundBank extends ChangeNotifier {
  final _clock = Stopwatch()..start();
  final _levels = <String, double>{};
  final _muted = <String>{Channel.ambient.name};
  final _last = <Cue, int>{};
  final _missing = <String>{};
  SoundOutput? _output;
  Completer<void>? _closing;
  bool enabled = true,
      haptics = false,
      ready = false,
      unavailable = false,
      saveFailed = false;
  bool _active = true;
  bool _boot = false;
  int? _startupAt;
  int _soundingUntil = 0;
  int get startupRemaining {
    final start = _startupAt;
    return start == null
        ? 0
        : (1500 - (_clock.elapsedMilliseconds - start)).clamp(0, 1500).toInt();
  }

  int _lastEvent = -500, _lastAutomatic = -500, _revision = 0;
  Future<void> _writes = Future.value();
  double get master => _levels['master'] ?? .75;
  double volume(Channel channel) => _levels[channel.name] ?? channel.initial;
  bool audible(Channel channel) => !_muted.contains(channel.name);
  double trim(Cue cue) => _levels['cue.${cue.name}'] ?? 1;
  bool available(Cue cue) => ready && !_missing.contains(cue.asset);
  bool get partial => ready && _missing.isNotEmpty;
  bool get supported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  Future<void> start() async {
    if (_output != null) shutdown();
    _levels.clear();
    _muted
      ..clear()
      ..add(Channel.ambient.name);
    _last.clear();
    _missing.clear();
    _lastEvent = _lastAutomatic = -500;
    enabled = true;
    haptics = saveFailed = ready = unavailable = false;
    _writes = Future.value();
    if (!supported) {
      unavailable = true;
      notifyListeners();
      return;
    }
    final output = _output = SoundOutput();
    final closing = _closing = Completer<void>();
    // Platform calls may outlive this host. End the wait (and its timer)
    // immediately on shutdown, even if the engine never replies.
    Future<T?> bounded<T>(Future<T> request, int seconds) =>
        Future.any<T?>([request, closing.future.then<T?>((_) => null)])
            .timeout(Duration(seconds: seconds));
    _boot = true;
    _active =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    try {
      final saved = await bounded(output.read(), 2);
      if (output != _output) return;
      if (saved != null && !_settingsEdited) {
        final prefs = jsonDecode(saved) as Map<String, dynamic>;
        enabled = prefs['enabled'] != false;
        haptics = prefs['haptics'] == true;
        if (prefs['muted'] case final List muted) {
          _muted
            ..clear()
            ..addAll(muted.whereType<String>());
        }
        if (prefs['levels'] case final Map levels) {
          for (final e in levels.entries) {
            if (e.key is String && e.value is num) {
              _levels[e.key as String] = (e.value as num)
                  .clamp(0, 1)
                  .toDouble();
            }
          }
        }
      }
    } on MissingPluginException {
      if (output != _output) return;
      unavailable = true;
      notifyListeners();
      return;
    } catch (_) {
      if (output != _output) return;
      saveFailed = true;
    }
    if (output != _output) return;
    try {
      final names = Cue.values.map((c) => c.asset).toSet().toList();
      final failed = await bounded(output.load(names), 12);
      if (output != _output || failed == null) return;
      _missing.addAll(failed);
      ready = names.any((name) => !_missing.contains(name));
      unavailable = !ready;
      _startIfReady();
    } catch (_) {
      if (output != _output) return;
      unavailable = true;
    }
    notifyListeners();
  }

  void _startIfReady() {
    if (!_boot || !ready || !_active || _output?.unlocked != true) return;
    _boot = false;
    if (!available(Cue.startup) ||
        !enabled ||
        !audible(Channel.interface) ||
        master * volume(Channel.interface) * trim(Cue.startup) == 0) {
      return;
    }
    _startupAt = _clock.elapsedMilliseconds;
    play(Cue.startup);
  }

  void interaction() {
    _boot = false;
    if (enabled && _output?.unlocked == false) _output?.unlock();
  }

  void lifecycle(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (!_active) {
      _boot = false;
      stop();
    } else if (_boot && ready) {
      _startIfReady();
      notifyListeners();
    }
  }

  void shutdown() {
    _closing?.complete();
    _closing = null;
    _revision++;
    _settingsEdited = false;
    _soundingUntil = 0;
    _boot = false;
    _startupAt = null;
    final output = _output;
    _output = null;
    ready = false;
    if (output != null) unawaited(_quiet(output.dispose()));
  }

  Future<void> _quiet(Future<void> call) async {
    try {
      await call;
    } catch (_) {
      /* Audio is optional, including on engine detach. */
    }
  }

  void stop() {
    if (_clock.elapsedMilliseconds >= _soundingUntil) return;
    _soundingUntil = 0;
    final output = _output;
    if (output != null) unawaited(_quiet(output.stop()));
  }

  bool _settingsEdited = false;

  void change({
    bool? power,
    bool? vibration,
    Channel? channel,
    bool? on,
    double? level,
    Cue? cue,
    bool save = true,
  }) {
    _settingsEdited = true;
    _revision++;
    if (power != null) enabled = power;
    if (vibration != null) haptics = vibration;
    if (on != null && channel != null) {
      if (on) {
        _muted.remove(channel.name);
      } else {
        _muted.add(channel.name);
      }
    }
    if (level != null) {
      _levels[cue != null ? 'cue.${cue.name}' : channel?.name ?? 'master'] =
          level.clamp(0, 1).toDouble();
    }
    if (power == true) interaction();
    stop();
    notifyListeners();
    if (save) persist();
  }

  void persist() {
    final output = _output;
    if (output == null) return;
    final json = jsonEncode({
      'enabled': enabled,
      'haptics': haptics,
      'muted': _muted.toList(),
      'levels': _levels,
    });
    _writes = _writes.then((_) async {
      try {
        await output.save(json);
        if (output != _output) return;
        if (saveFailed) {
          saveFailed = false;
          notifyListeners();
        }
      } catch (_) {
        if (output != _output) return;
        saveFailed = true;
        notifyListeners();
      }
    });
  }

  // A button's semantic action or a route transition gets first choice.
  // Canceled gestures never call confirm on the ink feature.
  void confirmed() {
    if (!_active || _output == null) return;
    if (haptics && !kIsWeb) unawaited(_quiet(HapticFeedback.selectionClick()));
    final revision = _revision;
    scheduleMicrotask(() {
      if (revision == _revision &&
          _clock.elapsedMilliseconds - _lastEvent > 65) {
        play(Cue.tap);
      }
    });
  }

  void play(
    Cue cue, {
    bool automatic = false,
    bool preview = false,
    double strength = 1,
  }) {
    _revision++;
    final output = _output;
    if (output == null ||
        !_active ||
        !enabled ||
        !available(cue) ||
        !audible(cue.channel)) {
      return;
    }
    final gain = master * volume(cue.channel) * trim(cue) * strength;
    if (gain <= 0) return;
    final now = _clock.elapsedMilliseconds;
    if (preview) {
      stop();
    } else {
      // Closing a finished lesson or tour must not bury its feedback.
      if (cue == Cue.close && now - (_last[Cue.complete] ?? -1000) < 300) {
        return;
      }
      if (cue == Cue.select && now - _lastEvent < 55) return;
      if (now - (_last[cue] ?? -1000) < (cue == Cue.focus ? 430 : 65)) return;
      if (automatic) {
        if (now - _lastAutomatic < 135 || now - _lastEvent < 90) return;
        _lastAutomatic = now;
      }
      if (cue != Cue.startup && now - (_last[Cue.startup] ?? -2000) < 1500) {
        stop();
        _last.remove(Cue.startup);
      }
    }
    _lastEvent = now;
    _last[cue] = now;
    _soundingUntil = now + 1600;
    unawaited(_quiet(output.play(cue.asset, gain.clamp(0, 1).toDouble())));
  }
}

class SoundRoutes extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) sound.play(Cue.open);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    sound.play(Cue.close);
  }
}

class SoundHost extends StatefulWidget {
  const SoundHost({required this.child, super.key});
  final Widget child;
  @override
  State<SoundHost> createState() => _SoundHostState();
}

class _SoundHostState extends State<SoundHost> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (kIsWeb) HardwareKeyboard.instance.addHandler(_unlock);
    unawaited(sound.start());
  }

  bool _unlock(KeyEvent event) {
    if (event is KeyDownEvent) sound.interaction();
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      sound.lifecycle(state);
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (kIsWeb) HardwareKeyboard.instance.removeHandler(_unlock);
    sound.shutdown();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => sound.interaction(),
    onPointerUp: kIsWeb ? (_) => sound.interaction() : null,
    child: widget.child,
  );
}
