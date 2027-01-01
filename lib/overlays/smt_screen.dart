import 'package:material_ui/material_ui.dart';

import '../explorer/smt.dart';
import 'pause_on_leave.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

const _body = TextStyle(color: ink, fontFamily: mono, height: 1.4);

class SmtScreen extends StatefulWidget {
  const SmtScreen({super.key});
  @override
  State<SmtScreen> createState() => _SmtScreenState();
}

class _SmtScreenState extends State<SmtScreen>
    with SingleTickerProviderStateMixin, PauseOnLeave<SmtScreen> {
  Pairing pairing = Pairing.mixed;
  Placement placement = Placement.smt;
  late List<ThreadRun> runs = _compare();
  List<ThreadRun> _compare() => [
    for (final p in Placement.values) ThreadRun(pairing, p),
  ];
  ThreadRun get run => runs[placement.index];
  int step = 0;
  late final AnimationController clock = AnimationController(vsync: this)
    ..addListener(_advance);

  void _advance() {
    final next = (clock.value * run.steps.length).floor().clamp(
      0,
      run.steps.length - 1,
    );
    if (clock.isCompleted) {
      sound.play(Cue.retire, automatic: true);
    } else if (next != step) {
      _sonify(next);
    }
    if (next != step || clock.isCompleted) setState(() => step = next);
  }

  void _sonify(int index) {
    final frame = run.steps[index];
    sound.play(
      frame.a.waiting || frame.b.waiting ? Cue.wait : Cue.execute,
      automatic: true,
    );
  }

  void _seek(int index) {
    if (step != index) _sonify(index);
    clock.stop();
    setState(() => step = index);
  }

  void _toggle() {
    if (clock.isAnimating) return _seek(step);
    if (step == run.steps.length - 1) step = 0;
    _sonify(step);
    clock.duration = Duration(milliseconds: run.steps.length * 950);
    clock.forward(from: step / run.steps.length);
    setState(() {});
  }

  @override
  void pausePlayback() {
    if (clock.isAnimating) _seek(step);
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  Widget _lane(bool first) {
    final name = first ? 'A' : 'B';

    return Row(
      children: [
        SizedBox(
          width: 20,
          child: Text(
            name,
            style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
          ),
        ),
        for (int i = 0; i < ThreadRun.work + pairing.second.length; i++)
          Expanded(
            child: i >= run.steps.length
                ? const SizedBox.shrink()
                : _cell(i, first ? run.steps[i].a : run.steps[i].b, name),
          ),
      ],
    );
  }

  Widget _cell(int i, Issue issue, String name) => Semantics(
    label: 'Thread $name, step ${i + 1}, ${issue.label}',
    button: true,
    selected: step == i,
    child: InkWell(
      enableFeedback: false,
      onTap: () => _seek(i),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: i == step ? butter : panel,
          border: Border.all(color: ink, width: i == step ? 2 : 1),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            issue.waiting ? 'W' : issue.request?.code ?? '·',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: ink,
              decoration: i == step ? TextDecoration.underline : null,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _timeline() {
    final row = run.steps[step];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(placement.detail, style: _body),
          const SizedBox(height: 10),
          _lane(true),
          _lane(false),
          const SizedBox(height: 6),
          const Text(
            'I integer   M memory   V vector   W wait',
            style: TextStyle(color: ink, fontSize: 12),
          ),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Step ${step + 1}/${run.steps.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: ink,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Earlier step',
                onPressed: step == 0 ? null : () => _seek(step - 1),
                icon: const Icon(Icons.skip_previous),
              ),
              IconButton.filled(
                style: keyStyle(
                  fill: clock.isAnimating ? mint : panel,
                  inset: 5,
                ),
                tooltip: clock.isAnimating ? 'Pause schedule' : 'Play schedule',
                onPressed: _toggle,
                icon: Icon(
                  clock.isAnimating
                      ? Icons.pause
                      : step == run.steps.length - 1
                      ? Icons.replay
                      : Icons.play_arrow,
                ),
              ),
              IconButton(
                tooltip: 'Later step',
                onPressed: step == run.steps.length - 1
                    ? null
                    : () => _seek(step + 1),
                icon: const Icon(Icons.skip_next),
              ),
            ],
          ),
          Text(
            'A  ${row.a.label}',
            style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
          ),
          Text(
            'B  ${row.b.label}',
            style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
          ),
          if (row.a.waiting || row.b.waiting)
            const Text(
              'Both requested the integer slot. The waiting thread retries next step.',
              style: _body,
            )
          else if (row.a.issued && row.b.issued)
            Text(
              placement == Placement.smt
                  ? 'Different slots let both threads advance on this core.'
                  : 'Each core serves its own thread.',
              style: _body,
            )
          else
            const Text(
              'Only one thread has work scheduled here.',
              style: _body,
            ),
        ],
      ),
    );
  }

  Widget _compareRow(ThreadRun option) {
    final active = option.placement == placement;
    final baseline = runs.first.steps.length;
    final steps = option.steps.length;
    return InkWell(
      enableFeedback: false,
      onTap: () {
        placement = option.placement;
        _seek(0);
      },
      child: Container(
        decoration: BoxDecoration(
          color: active ? butter : panel,
          border: const Border(bottom: rule),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  active ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 18,
                  color: ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    option.placement.label,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${option.steps.length} steps',
                  style: const TextStyle(color: ink),
                ),
              ],
            ),
            const SizedBox(height: 5),
            MetricBar(
              value: steps / baseline,
              scale: !active || steps == baseline
                  ? null
                  : steps < baseline
                  ? MetricScale.gain
                  : MetricScale.loss,
              label: '$steps steps compared with $baseline in sequence',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: panel,
    appBar: AppBar(
      backgroundColor: panel,
      foregroundColor: ink,
      title: const Text('SMT lab'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              const Text(
                'Two threads, one core',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              const Text(
                'The Ryzen 9 9900X supports 24 threads across 12 cores using simultaneous multithreading (SMT).',
                style: _body,
              ),
              const SizedBox(height: 8),
              const Text(
                'A runs integer work. Choose B’s requests.',
                style: _body,
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final p in Pairing.values)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: p == pairing,
                      onSelected: (_) {
                        pairing = p;
                        runs = _compare();
                        _seek(0);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _timeline(),
              const SizedBox(height: 12),
              Text(
                '${run.overlap} steps in parallel  ·  ${run.waits} waits',
                style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Compare the same 12 requests. Tap a placement to inspect its schedule.',
                style: _body,
              ),
              for (final option in runs) _compareRow(option),
              const SizedBox(height: 8),
              const Text(
                'Simplified model. Each core has one slot per resource class. Each thread requests one slot per step. Steps are illustrative and do not measure CPU cycles or speedup.',
                style: _body,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
