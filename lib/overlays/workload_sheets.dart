import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../explorer/workload.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

const _heading = TextStyle(
  fontWeight: FontWeight.bold,
  fontSize: 20,
  color: ink,
);
const _body = TextStyle(
  fontFamily: mono,
  fontSize: 15,
  height: 1.4,
  color: ink,
);

class _Sheet extends StatelessWidget {
  const _Sheet(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    ),
  );
}

class WorkloadGuide extends StatelessWidget {
  const WorkloadGuide({super.key, this.live = false});
  final bool live;
  @override
  Widget build(BuildContext context) => _Sheet([
    SheetHeading(
      live ? 'Live activity' : 'Reading the map',
      live ? Icons.sensors : Icons.grid_view_rounded,
      close: 'Close map guide',
    ),
    if (live)
      const Text(
        'Each numbered core has two threads, A on the left and B on the right. A moving dot means active, a dash means waiting and a blank strip means idle. The lower bars count L1 and L2 touches. Tap a core to see both threads and its relative heat.',
        style: _body,
      ),
    if (live)
      const Text(
        'Each thread runs a separate copy of a scripted job. The two streams start at different ticks and share one modeled issue slot per core. This is a teaching rule. Presets loop and switching starts a new timeline while keeping your view.',
        style: _body,
      ),
    if (live) const Text('Reading the map', style: _heading),
    ...const [
      Text(
        '$processor · Illustrative model only. Ticks show an ordering of events. They do not measure time, performance or temperatures.',
        style: _body,
      ),
      Text(
        'Drag to orbit, pinch or scroll to zoom and tap a site to inspect it. Tap again to restore the overview. Crosses mark disabled sites.',
        style: _body,
      ),
    ],
    if (!live)
      const Text(
        'A dot marks a core issuing or finishing work. A dash means it is waiting for input or memory. A number alone means idle. Each modeled core looks at four instructions at a time and starts at most one per tick. Independent work may pass a blocked operation.',
        style: _body,
      ),
    ...const [
      Text(
        'On the activity map, the blue bar under each CCD name shows the share of active threads in Live or active cores in Workloads.',
        style: _body,
      ),
      Text(
        'The down arrow counts requests to the I/O die. The up arrow counts replies. I/O counts requests being serviced. The Fabric bar and I/O marks show traffic on a scale of 0 to 24 per tick. After misses in L1, L2 and L3, data from RAM can pass through the L3 interface without filling L3.',
        style: _body,
      ),
      Divider(),
      Text('Simulated heat', style: _heading),
      Text(
        'Blue means cool, cyan means warmer and yellow means hot. Longer bars show more heat. The model uses recent core activity, L3 touches, transfers and memory service. The scale stays fixed across workloads and has no temperature units. Tap Heat again to restore the activity map.',
        style: _body,
      ),
      Divider(),
      Text('Cache map', style: _heading),
      Text(
        'The two halves of each site count L1 and L2 touches over four ticks. The six L3 bars on each die show traffic by core in number order. A lookup counts once at each level it checks. A return from RAM adds one touch at all three levels. A full bar on a teal tile means four or more touches.',
        style: _body,
      ),
    ],
    if (!live)
      const Text(
        'Load sources and job placement are scripted. The model omits contention, thread sharing and real scheduler policies.',
        style: _body,
      ),
  ]);
}

class WorkloadComparison extends StatefulWidget {
  const WorkloadComparison({
    super.key,
    required this.baseline,
    required this.current,
  });
  final WorkloadRun baseline, current;
  @override
  State<WorkloadComparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<WorkloadComparison> {
  late WorkloadRun a = widget.baseline;

  Widget _row(
    String label,
    Object left,
    Object right, {
    bool heading = false,
    bool activity = false,
  }) {
    Widget cell(Object value, WorkloadRun run) => Expanded(
      flex: 3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: value is String ? 12 : 15,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            if (activity) ...[
              const SizedBox(height: 4),
              MetricBar(
                scale: MetricScale.utilization,
                value: run.active / (12 * run.frames.length),
                label:
                    '${run.active} active out of ${12 * run.frames.length} core-ticks',
              ),
            ],
          ],
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: heading ? outline : rule),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: heading
                  ? _body.copyWith(fontWeight: FontWeight.bold)
                  : _body,
            ),
          ),
          cell(left, a),
          cell(right, widget.current),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.current;
    return _Sheet([
      const SheetHeading(
        'Compare runs',
        Icons.compare_arrows,
        close: 'Close comparison',
      ),
      const Text('$processor · Full runs', style: _body),
      const Text('Choose a baseline or keep the pinned run.', style: _body),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final preset in CpuPreset.values)
            ChoiceChip(
              label: Text(preset.title),
              selected: a.preset == preset,
              onSelected: (_) => setState(() => a = WorkloadRun.preset(preset)),
            ),
        ],
      ),
      _row('Model totals', 'Baseline', 'Current', heading: true),
      _row('Workload', a.title, b.title),
      _row('Elapsed ticks', a.frames.length, b.frames.length),
      _row('Operations', a.operations, b.operations),
      _row('Active', a.active, b.active, activity: true),
      _row('Memory wait', a.memory, b.memory),
      _row('Input wait', a.dependency, b.dependency),
      _row('RAM reads', a.reads, b.reads),
      _row('Ready but queued', a.queued, b.queued),
      if (a.code != null)
        Text(
          'Baseline · ${a.code!.map((op) => op.label).join(', ')}',
          style: _body,
        ),
      if (b.code != null)
        Text(
          'Current · ${b.code!.map((op) => op.label).join(', ')}',
          style: _body,
        ),
      const Text(
        'Active and waiting totals count core-ticks across all twelve cores. The blue bars show the active share of available core-ticks. A ready operation counts once per tick it waits for an issue slot. Jobs differ in size, so elapsed ticks alone cannot rank performance.',
        style: _body,
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, b),
        child: const Text('Pin current as baseline'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, a),
        child: const Text('Keep selected baseline'),
      ),
    ]);
  }
}

class InstructionEditor extends StatefulWidget {
  const InstructionEditor(
    this.initial, {
    super.key,
    this.sample = sampleProgram,
  });
  final List<Instruction> sample;
  final List<Instruction> initial;
  @override
  State<InstructionEditor> createState() => _EditorState();
}

class _EditorState extends State<InstructionEditor> {
  late final code = [...widget.initial];

  @override
  Widget build(BuildContext context) {
    final preview = code.isEmpty ? null : WorkloadRun.sandbox(code);
    return _Sheet([
      const SheetHeading(
        'Instruction sandbox',
        Icons.code,
        fill: panel,
        close: 'Close editor',
      ),
      const Text(
        'Build up to eight operations on Core 1. LD reads 7 from the chosen source. ADD +1 and MUL ×2 use the previous result, starting from 1. ADD 2+3 is independent.',
        style: _body,
      ),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final op in Instruction.values)
            TextButton(
              style: keyStyle(raised: false, inset: 7),
              onPressed: code.length == 8
                  ? null
                  : () {
                      setState(() => code.add(op));
                      sound.play(switch (op) {
                        Instruction.l1 => Cue.l1,
                        Instruction.l2 => Cue.l2,
                        Instruction.l3 => Cue.l3,
                        Instruction.ram => Cue.ram,
                        _ => Cue.execute,
                      });
                    },
              child: KeyLabel(op.label, icon: Icons.add),
            ),
        ],
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${code.length}/8 · ${preview?.frames.length ?? 0} ticks'),
          TextButton(
            onPressed: () => setState(() {
              code
                ..clear()
                ..addAll(widget.sample);
            }),
            child: const Text('Sample'),
          ),
          TextButton(
            onPressed: () => setState(code.clear),
            child: const Text('Clear'),
          ),
        ],
      ),
      if (preview != null) ...[
        _line(null, null),
        for (int i = 0; i < code.length; i++) _line(i, preview.sandboxOps[i]),
      ],
      FilledButton.icon(
        style: keyStyle(),
        onPressed: code.isEmpty
            ? null
            : () =>
                  Navigator.pop(context, List<Instruction>.unmodifiable(code)),
        icon: const Icon(Icons.memory),
        label: const Text('Load sequence'),
      ),
      const Text(
        'The table shows the first and last tick of each operation. Try putting independent work after a blocked multiply, then step through the run.',
        style: _body,
      ),
    ]);
  }

  Widget _line(int? i, ScheduledOp? s) {
    final style = TextStyle(
      fontSize: 13,
      fontWeight: s == null ? FontWeight.bold : FontWeight.normal,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: i == null ? outline : rule),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              s == null ? 'Operation' : '${i! + 1} ${s.op.label}',
              style: style,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              s == null ? 'Ticks' : '${s.start + 1}–${s.end}',
              style: style,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(s == null ? 'Result' : '${s.result}', style: style),
          ),
          SizedBox(
            width: 44,
            child: i == null
                ? null
                : IconButton(
                    style: keyStyle(raised: false, inset: 4),
                    tooltip: 'Remove operation ${i + 1}',
                    onPressed: () => setState(() => code.removeAt(i)),
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                  ),
          ),
        ],
      ),
    );
  }
}
