import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/learning.dart';
import '../explorer/scene.dart';
import 'orbit_viewport.dart';
import 'pause_on_leave.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

const _stops = [
  (
    'The package',
    'Orbit the package. The metal heat spreader carries heat from the silicon to the cooler.',
  ),
  (
    'Separate the layers',
    'The lid lifts away from the substrate. The gold contacts are on the underside.',
  ),
  (
    'Three dies',
    'Two compute dies sit above the larger I/O die in this schematic. Follow CCD 1 into the processor.',
  ),
  (
    'Inside a CCD',
    'Six sites are enabled on this CCD. Both CCDs contribute six cores each. The strip between rows is shared L3.',
  ),
  (
    'Inside a core',
    'The instruction cache feeds the decoders. Follow dispatch toward the integer units that execute an addition.',
  ),
  (
    'The I/O die',
    'The memory controller links the CPU to DDR5. Infinity Fabric carries requests between the CCDs and the I/O die.',
  ),
];

class TourScreen extends StatefulWidget {
  const TourScreen(this.learning, {super.key});
  final Learning learning;
  @override
  State<TourScreen> createState() => _TourState();
}

class _TourState extends State<TourScreen> with PauseOnLeave<TourScreen> {
  final game = ExplorerScene(refined: true);
  late int stop = widget.learning.checkpoint;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && stop != 0) _visit(stop);
    });
  }

  void _enter(Part part) {
    game.select(part);
    game.enter();
  }

  void _visit(int next) {
    if (next == _stops.length) {
      widget.learning.toured = true;
      sound.play(Cue.complete);
      widget.learning.checkpoint = 0;
      widget.learning.save();
      Navigator.pop(context);
      return;
    }
    final depth = switch (next) {
      0 || 1 => 0,
      2 => 1,
      3 || 5 => 2,
      _ => 3,
    };
    if (game.trace != null) game.back();
    if (game.trail.length > 1 && ((game.level == Level.io) != (next == 5))) {
      game.goTo(1);
    }
    if (game.trail.length > depth) game.goTo(depth);
    if (depth == 0) {
      if (game.expanded != (next == 1)) game.toggleLayers();
      if (next == 0) game.reset();
    } else {
      if (game.trail.isEmpty) _enter(packageParts.first);
      if (game.level == Level.dies && depth > 1) {
        _enter(next == 5 ? dies.last : dies.first);
      }
      if (depth == 3) {
        if (game.level == Level.ccd) _enter(ccdParts.first);
        game.startTrace();
        if (!game.reducedMotion) game.playTrace();
      }
    }
    if (next == _stops.length - 1) _pause();
    if (widget.learning.checkpoint != next) {
      widget.learning.checkpoint = next;
      widget.learning.save();
    }
    setState(() => stop = next);
  }

  void _pause() {
    timer?.cancel();
    timer = null;
  }

  void _toggle() {
    setState(() {
      if (timer != null) {
        _pause();
      } else {
        timer = Timer.periodic(
          const Duration(seconds: 14),
          (_) => _visit(stop + 1),
        );
      }
    });
  }

  @override
  void pausePlayback() {
    if (timer != null) setState(_pause);
  }

  @override
  void dispose() {
    _pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 360 || size.height < 600;
    game.pixelRatio = MediaQuery.devicePixelRatioOf(context);
    game.reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: panel,
        title: const FittedBox(child: Text('Guided tour')),
        actions: [
          IconButton(
            style: keyStyle(fill: timer == null ? sky : mint, inset: 5),
            tooltip: timer == null ? 'Auto-advance' : 'Pause tour',
            onPressed: stop == _stops.length - 1 ? null : _toggle,
            icon: Icon(timer == null ? Icons.play_arrow : Icons.pause),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: Row(
                    children: [
                      for (int i = 0; i < _stops.length; i++)
                        Expanded(
                          child: Semantics(
                            label: 'Stop ${i + 1}',
                            selected: stop == i,
                            child: Container(
                              height: 25,
                              alignment: Alignment.center,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: surface(
                                i == stop
                                    ? butter
                                    : i < stop
                                    ? mint
                                    : panel,
                              ),
                              child: i < stop
                                  ? const Icon(Icons.check, size: 16)
                                  : FittedBox(
                                      child: Text(
                                        '${i + 1}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          decoration: i == stop
                                              ? TextDecoration.underline
                                              : null,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: OrbitViewport(
                    game: game,
                    label: _stops[stop].$1,
                    onMove: game.move,
                    onTap: (_) {},
                    onTouch: (d) {
                      game.touches += d;
                      if (timer != null) setState(_pause);
                    },
                  ),
                ),
                const FittedBox(
                  child: Text(
                    'simplified schematic, not to scale',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                Container(
                  margin: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: compact ? 9 : 14,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: compact ? 8 : 14,
                  ),
                  decoration: surface(stop.isEven ? lavender : sky, true),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${stop + 1}/${_stops.length} · ${_stops[stop].$1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 19,
                            color: ink,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 4 : 6),
                      // Allow five lines on a 320 px phone. Keep a fresh scroll
                      // position at each stop for readers using larger type.
                      SizedBox(
                        height: compact ? 96 : 102,
                        child: SingleChildScrollView(
                          key: ValueKey(stop),
                          child: Text(
                            _stops[stop].$2,
                            style: TextStyle(
                              fontFamily: mono,
                              height: compact ? 1.3 : 1.35,
                              fontSize: compact ? 14 : 15,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: stop == 0
                                  ? null
                                  : () {
                                      _pause();
                                      _visit(stop - 1);
                                    },
                              child: const KeyLabel(
                                'Previous',
                                icon: Icons.arrow_back,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                _pause();
                                _visit(stop + 1);
                              },
                              child: KeyLabel(
                                stop == _stops.length - 1 ? 'Finish' : 'Next',
                                icon: stop == _stops.length - 1
                                    ? Icons.done
                                    : Icons.arrow_forward,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
