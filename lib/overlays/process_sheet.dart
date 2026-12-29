import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/stage_animation.dart';
import 'pause_on_leave.dart';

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

  @override
  void initState() {
    super.initState();
    clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    clock.addListener(_syncPhase);
    clock.repeat();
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
    clock
      ..reset()
      ..repeat();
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
                Text(
                  '${step + 1}/${stages.length}',
                  style: const TextStyle(
                    color: Color(0xff1858de),
                    fontWeight: FontWeight.w700,
                  ),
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
                      decoration: BoxDecoration(
                        color: const Color(0xff102e5a),
                        borderRadius: BorderRadius.circular(16),
                      ),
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
                            color: const Color(0xff165be3),
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'Tap a phase to inspect it',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 13,
                              color: Color(0xff536682),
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
                            Material(
                              color: i == active
                                  ? const Color(0xffeaf2ff)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: () => _jump(i),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '0${i + 1}',
                                        style: TextStyle(
                                          color: i == active
                                              ? const Color(0xff165be3)
                                              : const Color(0xff798ba7),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              stage.$3[i].$1,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              stage.$3[i].$2,
                                              style: const TextStyle(
                                                fontFamily: 'Roboto',
                                                color: Color(0xff344867),
                                                height: 1.35,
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
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: step > 0 ? () => _change(step - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Previous'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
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
