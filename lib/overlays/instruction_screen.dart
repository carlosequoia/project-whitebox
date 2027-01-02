import 'package:material_ui/material_ui.dart';

import '../explorer/instruction_game.dart';
import '../explorer/instruction_lab.dart';
import '../explorer/workload.dart';
import 'orbit_viewport.dart';
import 'workload_sheets.dart';
import 'cpu_theme.dart';
import 'playback_controls.dart';

const _body = TextStyle(
  fontFamily: mono,
  height: 1.35,
  color: ink,
  fontSize: 14,
);

class InstructionScreen extends StatefulWidget {
  const InstructionScreen({super.key, this.program, required this.onProgram});
  final List<Instruction>? program;
  final ValueChanged<List<Instruction>> onProgram;
  @override
  State<InstructionScreen> createState() => _InstructionScreenState();
}

class _InstructionScreenState extends State<InstructionScreen> {
  late final game = InstructionGame(widget.program ?? labExample);
  InstructionLab get lab => game.lab;

  Future<void> _sheet(bool editor) async {
    if (lab.playing) game.edit(lab.toggle);
    final result = await showModalBottomSheet<List<Instruction>>(
      context: context,
      backgroundColor: panel,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => editor
          ? InstructionEditor(lab.code, sample: labExample)
          : _Comparison(lab),
    );
    if (mounted && result != null) {
      game.edit(() => lab.load(result));
      widget.onProgram(lab.code);
    }
  }

  Widget _mode(IssuePlan plan) {
    final active = lab.mode == plan.mode;
    return Expanded(
      child: Semantics(
        selected: active,
        child: TextButton(
          style: keyStyle(raised: false, selected: active, inset: 5),
          onPressed: () => game.edit(() => lab.select(plan.mode)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KeyLabel(
                plan.mode.label,
                icon: active
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${plan.ticks} ticks · ${plan.utilization}% issued',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls() => PlaybackControls(
    playing: lab.playing,
    ended: lab.ended,
    speed: lab.speed,
    onFirst: () => game.edit(() => lab.seek(0)),
    onPrevious: lab.tick == 0
        ? null
        : () => game.edit(() => lab.seek(lab.tick - 1)),
    onPlay: () => game.edit(lab.toggle),
    onNext: lab.tick + 1 == lab.plan.ticks
        ? null
        : () => game.edit(() => lab.seek(lab.tick + 1)),
    onSpeed: () =>
        game.edit(() => lab.speed = lab.speed == 2 ? .5 : lab.speed * 2),
  );
  Widget _detail() {
    final row = lab.row;
    final op = lab.plan.ops[row];
    final text = lab.ended
        ? 'Finished in ${lab.plan.ticks} ticks. Final result ${lab.plan.result}.'
        : lab.plan.describe(row, lab.tick);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                '#${row + 1}  ${op.op.label}',
                style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
              ),
              Text(
                'Tick ${lab.tick + 1}/${lab.plan.ticks}',
                style: const TextStyle(color: ink),
              ),
            ],
          ),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(14) * 4.1,
            child: ReadoutScroll(
              key: ValueKey((row, lab.tick)),
              child: Text(text, style: _body),
            ),
          ),
        ],
      ),
    );
  }

  // Phase letters are legible on uncolored history and in grayscale.
  String _mark(OpPhase phase) => switch (phase) {
    OpPhase.outside || OpPhase.retired => '',
    OpPhase.slot || OpPhase.order || OpPhase.input => 'W',
    OpPhase.issue => 'I',
    OpPhase.running => 'R',
    OpPhase.ready => '=',
  };

  Widget _tick(OpPhase phase, bool current) {
    final mark = _mark(phase);
    return Container(
      height: current ? 30 : 22,
      alignment: Alignment.center,
      margin: const EdgeInsets.symmetric(horizontal: .5),
      decoration: BoxDecoration(
        color: current ? butter : panel,
        border: current
            ? Border.all(color: ink, width: 2)
            : mark.isEmpty
            ? const Border(bottom: rule)
            : Border.all(color: ink),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          mark,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ),
    );
  }

  static const _nameWidth = 96.0, _resultWidth = 48.0;

  // Keep the columns aligned across operations. Derive the visible range
  // from the playhead so edits, playback and resizing cannot leave it behind.
  Widget _timeline() => LayoutBuilder(
    builder: (context, bounds) {
      final ticks = lab.plan.ticks;
      final space = bounds.maxWidth - _nameWidth - _resultWidth;
      final count = (space / 48).floor().clamp(1, ticks);
      final first = lab.tick ~/ count * count;
      final end = (first + count).clamp(1, ticks);
      return Column(
        children: [
          if (count < ticks)
            Row(
              children: [
                IconButton(
                  tooltip: 'Earlier ticks',
                  onPressed: first == 0
                      ? null
                      : () => game.edit(() => lab.seek(first - count)),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      end == first + 1
                          ? 'Tick $end of $ticks'
                          : 'Ticks ${first + 1}–$end of $ticks',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Later ticks',
                  onPressed: end == ticks
                      ? null
                      : () => game.edit(() => lab.seek(end)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          Row(
            children: [
              const SizedBox(
                width: _nameWidth,
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text('Operation'),
                ),
              ),
              for (int t = first; t < first + count; t++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t < end ? '${t + 1}' : '',
                      style: TextStyle(
                        fontWeight: t == lab.tick ? FontWeight.bold : null,
                        decoration: t == lab.tick
                            ? TextDecoration.underline
                            : null,
                      ),
                    ),
                  ),
                ),
              const SizedBox(
                width: _resultWidth,
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: Text('Result'),
                ),
              ),
            ],
          ),
          for (int i = 0; i < lab.code.length; i++) _row(i, first, count),
        ],
      );
    },
  );

  Widget _row(int row, int first, int count) {
    final plan = lab.plan;
    final op = plan.ops[row];
    final tick = lab.tick;
    void inspect(int t) => game.edit(() {
      lab.pinned = row;
      lab.seek(t);
    });
    String description(int t) => 'Tick ${t + 1}. ${plan.describe(row, t)}';
    return SizedBox(
      height: 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _nameWidth,
            child: InkWell(
              enableFeedback: false,
              onTap: () =>
                  game.edit(() => lab.pinned = lab.pinned == row ? null : row),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '#${row + 1} ${op.op.label}',
                      style: TextStyle(
                        color: ink,
                        backgroundColor: lab.row == row ? butter : null,
                        decoration: lab.row == row
                            ? TextDecoration.underline
                            : null,
                        fontWeight: lab.row == row
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              slider: true,
              excludeSemantics: true,
              label:
                  'Operation ${row + 1}, ${op.op.label}, ticks ${op.start + 1} through ${op.end}, result ${op.result}',
              value: description(tick),
              onTap: () => inspect(op.start),
              onIncrease: tick + 1 < plan.ticks
                  ? () => inspect(tick + 1)
                  : null,
              increasedValue: tick + 1 < plan.ticks
                  ? description(tick + 1)
                  : null,
              onDecrease: tick > 0 ? () => inspect(tick - 1) : null,
              decreasedValue: tick > 0 ? description(tick - 1) : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int t = first; t < first + count; t++)
                    if (t >= plan.ticks)
                      const Spacer()
                    else
                      Expanded(
                        child: Tooltip(
                          message: 'Operation ${row + 1}, tick ${t + 1}',
                          child: InkWell(
                            enableFeedback: false,
                            onTap: () => inspect(t),
                            child: Center(
                              child: _tick(plan.phase(row, t), t == tick),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: _resultWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '${op.result}',
                style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: panel,
    appBar: AppBar(
      backgroundColor: panel,
      foregroundColor: ink,
      titleSpacing: 0,
      title: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Instruction lab',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Reset View',
          onPressed: game.resetView,
          icon: const Icon(Icons.restart_alt),
        ),
        TextButton.icon(
          onPressed: () => _sheet(true),
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: const Text('Edit'),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: LayoutBuilder(
            builder: (context, bounds) => ValueListenableBuilder<int>(
              valueListenable: game.changed,
              child: SizedBox(
                height: (bounds.maxHeight * .36).clamp(158.0, 340.0),
                child: OrbitViewport(
                  game: game,
                  label: 'Zen 5 instruction route',
                  onReset: game.resetView,
                  onMove: game.move,
                  onTap: game.tap,
                  onTouch: (change) => game.touches += change,
                ),
              ),
              builder: (_, _, viewport) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Row(children: [for (final plan in lab.plans) _mode(plan)]),
                    viewport!,
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Illustrative ticks · simplified schematic, not to scale',
                        style: TextStyle(color: ink, fontSize: 11),
                      ),
                    ),
                    _controls(),
                    _detail(),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () => _sheet(false),
                          icon: const Icon(Icons.compare_arrows),
                          label: const Text('Compare'),
                        ),
                        TextButton(
                          onPressed: lab.pinned == null
                              ? null
                              : () => game.edit(() => lab.pinned = null),
                          child: Text(
                            lab.pinned == null
                                ? 'Auto-follow'
                                : 'Unpin #${lab.pinned! + 1}',
                          ),
                        ),
                      ],
                    ),
                    const Text(
                      'W wait   I issue   R run   = ready',
                      style: TextStyle(color: ink, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    _timeline(),
                    const Text(
                      'Tap a name to follow it or a tile to inspect a tick. Tap a core block to find an operation. Percentages show issue slots used in this model.',
                      style: _body,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Comparison extends StatelessWidget {
  const _Comparison(this.lab);
  final InstructionLab lab;
  Widget _line(
    String label,
    String a,
    String b, {
    bool selected = false,
    bool heading = false,
    bool slots = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
    decoration: BoxDecoration(
      color: selected ? butter : null,
      border: const Border(bottom: rule),
    ),
    child: Row(
      children: [
        for (final (index, text) in [label, a, b].indexed)
          Expanded(
            child: Column(
              children: [
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ink,
                    fontWeight: selected || heading
                        ? FontWeight.bold
                        : FontWeight.normal,
                    decoration:
                        selected || (heading && index - 1 == lab.mode.index)
                        ? TextDecoration.underline
                        : null,
                    fontSize: 13,
                  ),
                ),
                if (slots && index > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
                    child: MetricBar(
                      value: lab.plans[index - 1].utilization / 100,
                      scale: index - 1 == lab.mode.index
                          ? MetricScale.utilization
                          : null,
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
  String _issued(IssuePlan plan, int tick) {
    if (tick >= plan.ticks) return 'Done';
    final row = plan.issued[tick];
    return row < 0 ? 'Unused' : '#${row + 1}';
  }

  @override
  Widget build(BuildContext context) {
    final a = lab.plans.first, b = lab.plans.last;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeading(
              'Issue comparison',
              Icons.compare_arrows,
              fill: panel,
              close: 'Close issue comparison',
            ),
            const SizedBox(height: 6),
            const Text(
              'Both plans admit up to four operations and start one per tick. In order waits for earlier operations to start. Windowed allows ready work to pass a blocked operation. Both retire results in order.',
              style: _body,
            ),
            _line('Strategy', a.mode.label, b.mode.label, heading: true),
            _line('Ticks', '${a.ticks}', '${b.ticks}'),
            _line(
              'Slots used',
              '${a.utilization}%',
              '${b.utilization}%',
              slots: true,
            ),
            _line('Unused', '${a.unused}', '${b.unused}'),
            _line('Result', '${a.result}', '${b.result}'),
            const Text(
              'The model offers one issue slot per tick. The percentage counts ticks when an operation starts. An unused slot can coincide with work already in progress. Timing rules are illustrative.',
              style: _body,
            ),
            _line('Tick', a.mode.label, b.mode.label, heading: true),
            for (int i = 0; i < a.ticks || i < b.ticks; i++)
              _line(
                '${i + 1}',
                _issued(a, i),
                _issued(b, i),
                selected: i == lab.tick,
              ),
          ],
        ),
      ),
    );
  }
}
