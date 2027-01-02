import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/stage_animation.dart';
import 'pause_on_leave.dart';
import 'cpu_theme.dart';

/// Inspect one transfer at a time without advancing the overview underneath.
class ProcessSheet extends StatefulWidget {
  const ProcessSheet({
    super.key,
    required this.initialStep,
    required this.onStep,
  });
  final int initialStep;
  final ValueChanged<int> onStep;

  @override
  State<ProcessSheet> createState() => _ProcessSheetState();
}

class _ProcessSheetState extends State<ProcessSheet>
    with SingleTickerProviderStateMixin, PauseOnLeave<ProcessSheet> {
  late int step = widget.initialStep;
  final diagram = StageAnimation();
  final phase = ValueNotifier(0);
  late final AnimationController clock;
  final scroll = ScrollController();
  bool? _reduced;

  @override
  void initState() {
    super.initState();
    clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    clock.addListener(_syncPhase);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce == _reduced) return;
    if (reduce) {
      clock.stop();
    } else if (_reduced == null) {
      clock.repeat();
    }
    _reduced = reduce;
  }

  void _syncPhase() {
    phase.value = (clock.value * 3).floor().clamp(0, 2);
  }

  void _jump(int index) {
    clock.stop();
    // Freeze near the completed state of the chosen operation.
    clock.value = (index + .91) / 3;
    setState(() {});
  }

  void _change(int next) {
    widget.onStep(next);
    setState(() => step = next);
    scroll.jumpTo(0);
    clock.reset();
    if (_reduced != true) clock.repeat();
  }

  @override
  void pausePlayback() {
    if (clock.isAnimating) setState(() => clock.stop());
  }

  @override
  void dispose() {
    scroll.dispose();
    clock.dispose();
    phase.dispose();
    diagram.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = stages[step];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                StatusTag(
                  '${step + 1}/${stages.length}',
                  icon: Icons.route_outlined,
                  fill: butter,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    stage.$1,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close details',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    DecoratedBox(
                      decoration: surface(panel),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        child: AspectRatio(
                          aspectRatio: 320 / 126,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _Diagram(diagram, clock, step),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          style: keyStyle(
                            fill: clock.isAnimating ? mint : sky,
                            inset: 5,
                          ),
                          tooltip: clock.isAnimating
                              ? 'Pause detail'
                              : 'Play detail',
                          onPressed: () {
                            if (clock.isAnimating) {
                              clock.stop();
                            } else {
                              clock.repeat();
                            }
                            setState(() {});
                          },
                          icon: Icon(
                            clock.isAnimating
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_fill,
                            color: ink,
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'Tap a phase to inspect it',
                            style: TextStyle(
                              fontFamily: mono,
                              fontSize: 13,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: phase,
                      builder: (_, active, _) => Column(
                        children: [
                          for (int i = 0; i < stage.$3.length; i++)
                            Semantics(
                              selected: i == active,
                              child: TextButton(
                                style: keyStyle(
                                  raised: false,
                                  selected: i == active,
                                  inset: 9,
                                ),
                                onPressed: () => _jump(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Column(
                                        children: [
                                          Text('0${i + 1}'),
                                          if (i == active)
                                            const Icon(
                                              Icons.arrow_forward,
                                              size: 18,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(stage.$3[i].$1),
                                            const SizedBox(height: 4),
                                            Text(
                                              stage.$3[i].$2,
                                              style: copyStyle,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  style: keyStyle(inset: 8, fill: panel),
                  onPressed: step > 0 ? () => _change(step - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Previous'),
                ),
                FilledButton(
                  style: keyStyle(inset: 12, fill: sky),
                  onPressed: () => _change((step + 1) % stages.length),
                  child: Text(
                    step == stages.length - 1 ? 'Restart' : 'Next stage',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Diagram extends CustomPainter {
  _Diagram(this.diagram, this.clock, this.step) : super(repaint: clock);
  final StageAnimation diagram;
  final Animation<double> clock;
  final int step;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 126);
    diagram.draw(canvas, step, clock.value, expanded: true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Diagram old) => step != old.step || clock != old.clock;
}
