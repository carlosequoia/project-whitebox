import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/learning.dart';
import '../explorer/scene.dart';
import 'orbit_viewport.dart';
import 'pause_on_leave.dart';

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
    'The memory controller connects the processor to DDR5. Infinity Fabric carries requests between the compute dies and the I/O die.',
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
    game.pixelRatio = MediaQuery.devicePixelRatioOf(context);
    game.reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const FittedBox(child: Text('Guided tour')),
        actions: [
          IconButton(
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
                LinearProgressIndicator(value: (stop + 1) / _stops.length),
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
                  margin: const EdgeInsets.all(14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xffeff5fe),
                    borderRadius: BorderRadius.circular(16),
                  ),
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
                            color: Color(0xff122442),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 100,
                        child: SingleChildScrollView(
                          child: Text(
                            _stops[stop].$2,
                            style: const TextStyle(
                              fontFamily: 'Roboto',
                              height: 1.35,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: stop == 0
                                ? null
                                : () {
                                    _pause();
                                    _visit(stop - 1);
                                  },
                            child: const Text('Previous'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () {
                              _pause();
                              _visit(stop + 1);
                            },
                            child: Text(
                              stop == _stops.length - 1 ? 'Finish' : 'Next',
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
