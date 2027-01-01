import 'package:material_ui/material_ui.dart';

import '../audio/sound.dart';
import '../explorer/data.dart';
import '../explorer/prototype/comparison_game.dart';
import 'cpu_theme.dart';
import 'orbit_viewport.dart';
import 'sound_sheet.dart';

class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key});
  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  late final game = ComparisonGame();

  Widget _option(String label, bool selected, VoidCallback? action) => Expanded(
    child: Semantics(
      selected: selected,
      child: TextButton(
        style: keyStyle(
          selected: selected,
          fill: sky,
          inset: 5,
          fontSize: 13,
          minimum: const Size(0, 44),
        ),
        onPressed: action,
        child: KeyLabel(label),
      ),
    ),
  );

  Widget _switch(List<Widget> children) => Row(children: children);

  Widget _notice() {
    if (game.error case final error?) {
      return StatusTag(error, icon: Icons.error_outline, fill: pink);
    }
    if (game.selection case final selection?) {
      return StatusTag(
        selection,
        icon: Icons.center_focus_strong,
        fill: butter,
      );
    }
    return const StatusTag(
      'Tap a part · Drag to orbit · Pinch to zoom',
      icon: Icons.touch_app_outlined,
      fill: panel,
    );
  }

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
                                const PackageMark(size: 28),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Render lab · 9.5',
                                      style: TextStyle(
                                        color: ink,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                                SoundButton(
                                  () => showModalBottomSheet<void>(
                                    context: context,
                                    isScrollControlled: true,
                                    useSafeArea: true,
                                    showDragHandle: true,
                                    backgroundColor: panel,
                                    constraints: const BoxConstraints(
                                      maxWidth: 560,
                                    ),
                                    builder: (_) => const SoundSheet(),
                                  ),
                                ),
                                IconButton(
                                  style: keyStyle(
                                    fill: game.spinning ? mint : panel,
                                    inset: 5,
                                  ),
                                  tooltip: game.spinning
                                      ? 'Pause orbit'
                                      : 'Spin',
                                  onPressed: game.toggleSpin,
                                  icon: Icon(
                                    game.spinning
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: ink,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Reset View',
                                  onPressed: game.reset,
                                  icon: const Icon(
                                    Icons.restart_alt,
                                    color: ink,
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
                                  color: ink,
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
                            FittedBox(fit: BoxFit.scaleDown, child: _notice()),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.wb_sunny_outlined,
                                  size: 19,
                                  color: ink,
                                ),
                                const SizedBox(width: 7),
                                if (MediaQuery.textScalerOf(context)
                                        .scale(14) <=
                                    18)
                                  const Text(
                                    'Light',
                                    style: TextStyle(color: ink),
                                  ),
                                Expanded(
                                  child: Semantics(
                                    label: 'Light direction',
                                    child: Slider(
                                      value: game.light,
                                      min: -3.14,
                                      max: 3.14,
                                      activeColor: ink,
                                      onChangeEnd: (_) =>
                                          sound.play(Cue.select),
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
                                    color: ink,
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
                                        color: ink,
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
                                    color: ink,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const FittedBox(
                              child: Text(
                                'simplified schematic, not to scale',
                                style: TextStyle(color: ink, fontSize: 11),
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
