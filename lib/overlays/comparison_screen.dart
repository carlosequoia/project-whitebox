import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/prototype/comparison_game.dart';
import 'orbit_viewport.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _muted = Color(0xff536682),
    _panel = Color(0xfff1f6fd);

class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key});
  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  late final game = ComparisonGame();

  Widget _option(String label, bool selected, VoidCallback? action) => Expanded(
    child: TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        foregroundColor: selected ? Colors.white : _ink,
        backgroundColor: selected ? _ink : _panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: action,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    ),
  );

  Widget _switch(List<Widget> children) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      color: _panel,
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: Row(children: children),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          game.pixelRatio = MediaQuery.devicePixelRatioOf(context);
          final width = box.maxWidth.clamp(320.0, 640.0),
              height = box.maxHeight.clamp(480.0, double.infinity);
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: width,
                height: height,
                child: ValueListenableBuilder<int>(
                  valueListenable: game.changed,
                  child: OrbitViewport(
                    game: game,
                    onMove: game.move,
                    onTap: game.tap,
                    onTouch: (delta) => game.touches += delta,
                  ),
                  builder: (_, _, viewport) => Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.memory_rounded, color: _blue),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Render lab · 9.5',
                                      style: TextStyle(
                                        color: _blue,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: game.spinning
                                      ? 'Pause orbit'
                                      : 'Spin',
                                  onPressed: game.toggleSpin,
                                  icon: Icon(
                                    game.spinning
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: _ink,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Reset View',
                                  onPressed: game.reset,
                                  icon: const Icon(
                                    Icons.restart_alt,
                                    color: _ink,
                                  ),
                                ),
                              ],
                            ),
                            const FittedBox(
                              child: Text(
                                processor,
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                  color: _ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _switch([
                              _option(
                                '9 · Canvas',
                                !game.prototype,
                                () => game.compare(false),
                              ),
                              _option(
                                '9.5 · Shader',
                                game.prototype && !game.refined,
                                game.error == null
                                    ? () => game.compare(true)
                                    : null,
                              ),
                              _option(
                                'Refined',
                                game.prototype && game.refined,
                                game.error == null
                                    ? () => game.compare(true, refine: true)
                                    : null,
                              ),
                            ]),
                          ],
                        ),
                      ),
                      Expanded(child: viewport!),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Column(
                          children: [
                            FittedBox(
                              child: Text(
                                game.error ?? game.selection ?? 'Tap a part · Drag to orbit · Pinch to zoom',
                                style: TextStyle(
                                  color: game.selection == null
                                      ? _muted
                                      : _blue,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.wb_sunny_outlined,
                                  size: 19,
                                  color: _muted,
                                ),
                                const SizedBox(width: 7),
                                if (MediaQuery.textScalerOf(context)
                                        .scale(14) <=
                                    18)
                                  const Text(
                                    'Light',
                                    style: TextStyle(color: _ink),
                                  ),
                                Expanded(
                                  child: Semantics(
                                    label: 'Light direction',
                                    child: Slider(
                                      value: game.light,
                                      min: -3.14,
                                      max: 3.14,
                                      activeColor: _blue,
                                      onChanged: game.prototype
                                          ? (value) => setState(
                                              () => game.light = value,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  game.prototype ? 'Studio' : 'Fixed',
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            _switch([
                              for (final p in PackagePose.values)
                                _option(
                                  switch (p) {
                                    PackagePose.package => 'Package',
                                    PackagePose.layers => 'Layers',
                                    PackagePose.underside => 'Underside',
                                  },
                                  game.pose == p,
                                  () => game.show(p),
                                ),
                            ]),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Flutter · 60-frame average',
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  game.interval == null
                                      ? 'Sampling…'
                                      : '${game.interval!.toStringAsFixed(1)} ms',
                                  style: const TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const FittedBox(
                              child: Text(
                                'simplified schematic, not to scale',
                                style: TextStyle(color: _muted, fontSize: 11),
                              ),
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
        },
      ),
    ),
  );
}
