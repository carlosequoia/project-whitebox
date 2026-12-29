import 'package:material_ui/material_ui.dart';

import '../explorer/smt.dart';
import 'pause_on_leave.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _teal = Color(0xff00786f),
    _muted = Color(0xff536682),
    _panel = Color(0xfff1f6fd);
const _body = TextStyle(color: _muted, fontFamily: 'Roboto', height: 1.4);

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
    if (next != step || clock.isCompleted) setState(() => step = next);
  }

  void _seek(int index) {
    clock.stop();
    setState(() => step = index);
  }

  void _toggle() {
    if (clock.isAnimating) return _seek(step);
    if (step == run.steps.length - 1) step = 0;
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
    final color = first ? _blue : _teal;
    return Row(
      children: [
        SizedBox(
          width: 20,
          child: Text(
            name,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ),
        for (int i = 0; i < ThreadRun.work + pairing.second.length; i++)
          Expanded(
            child: i >= run.steps.length
                ? const SizedBox.shrink()
                : _cell(
                    i,
                    first ? run.steps[i].a : run.steps[i].b,
                    name,
                    color,
                  ),
          ),
      ],
    );
  }

  Widget _cell(int i, Issue issue, String name, Color color) => Semantics(
    label: 'Thread $name, step ${i + 1}, ${issue.label}',
    button: true,
    selected: step == i,
    child: InkWell(
      onTap: () => _seek(i),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: issue.waiting
              ? const Color(0xffffdda1)
              : issue.issued
              ? color
              : Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: i == step ? _ink : Colors.transparent,
            width: 2,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            issue.waiting ? 'W' : issue.request?.code ?? '·',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: issue.issued ? Colors.white : _ink,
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
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
      ),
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
            style: TextStyle(color: _muted, fontSize: 12),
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
                      color: _ink,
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
            style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
          ),
          Text(
            'B  ${row.b.label}',
            style: const TextStyle(color: _teal, fontWeight: FontWeight.bold),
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
    return InkWell(
      onTap: () {
        placement = option.placement;
        _seek(0);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  active ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 18,
                  color: _blue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    option.placement.label,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${option.steps.length} steps',
                  style: const TextStyle(color: _muted),
                ),
              ],
            ),
            const SizedBox(height: 5),
            LinearProgressIndicator(
              value: option.steps.length / runs.first.steps.length,
              color: active ? _blue : _muted,
              backgroundColor: _panel,
              minHeight: 5,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
      title: const Text('SMT lab'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const Text(
                'Two threads, one core',
                style: TextStyle(
                  color: _ink,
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
                      showCheckmark: false,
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
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.bold,
                ),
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
