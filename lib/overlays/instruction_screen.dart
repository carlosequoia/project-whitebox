import 'package:material_ui/material_ui.dart';

import '../explorer/instruction_game.dart';
import '../explorer/instruction_lab.dart';
import '../explorer/workload.dart';
import 'orbit_viewport.dart';
import 'workload_sheets.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _teal = Color(0xff00796d),
    _panel = Color(0xffeff5fe),
    _amber = Color(0xffffb44e),
    _muted = Color(0xff536682);
const _body = TextStyle(
  fontFamily: 'Roboto',
  height: 1.35,
  color: _ink,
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
      backgroundColor: Colors.white,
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
        button: true,
        child: InkWell(
          onTap: () => game.edit(() => lab.select(plan.mode)),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: active ? _ink : _panel,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    plan.mode.label,
                    style: TextStyle(
                      color: active ? Colors.white : _ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${plan.ticks} ticks · ${plan.utilization}% issued',
                    style: TextStyle(
                      color: active ? Colors.white : _muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls() => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      children: [
        IconButton(
          tooltip: 'First tick',
          onPressed: () => game.edit(() => lab.seek(0)),
          icon: const Icon(Icons.first_page),
        ),
        IconButton(
          tooltip: 'Previous tick',
          onPressed: lab.tick == 0
              ? null
              : () => game.edit(() => lab.seek(lab.tick - 1)),
          icon: const Icon(Icons.skip_previous),
        ),
        FilledButton.icon(
          onPressed: () => game.edit(lab.toggle),
          icon: Icon(
            lab.playing
                ? Icons.pause
                : lab.ended
                ? Icons.replay
                : Icons.play_arrow,
          ),
          label: Text(
            lab.playing
                ? 'Pause'
                : lab.ended
                ? 'Replay'
                : 'Play',
          ),
        ),
        IconButton(
          tooltip: 'Next tick',
          onPressed: lab.tick + 1 == lab.plan.ticks
              ? null
              : () => game.edit(() => lab.seek(lab.tick + 1)),
          icon: const Icon(Icons.skip_next),
        ),
        TextButton(
          onPressed: () =>
              game.edit(() => lab.speed = lab.speed == 2 ? .5 : lab.speed * 2),
          child: Text('${lab.speed == .5 ? "0.5" : lab.speed.toInt()}×'),
        ),
      ],
    ),
  );

  Widget _detail() {
    final row = lab.row;
    final op = lab.plan.ops[row];
    final text = lab.ended
        ? 'Finished in ${lab.plan.ticks} ticks. Final result ${lab.plan.result}.'
        : lab.plan.describe(row, lab.tick);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                '#${row + 1}  ${op.op.label}',
                style: const TextStyle(
                  color: _blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Tick ${lab.tick + 1}/${lab.plan.ticks}',
                style: const TextStyle(color: _ink),
              ),
            ],
          ),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(14) * 4.1,
            child: SingleChildScrollView(child: Text(text, style: _body)),
          ),
        ],
      ),
    );
  }

  Color _color(OpPhase stage) => switch (stage) {
    OpPhase.outside || OpPhase.retired => _panel,
    OpPhase.slot || OpPhase.order || OpPhase.input => _amber,
    OpPhase.issue => _blue,
    OpPhase.running => _teal,
    OpPhase.ready => const Color(0xff9aaac2),
  };

  Widget _row(int row) {
    final plan = lab.plan;
    final op = plan.ops[row];
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          SizedBox(
            width: 106,
            child: InkWell(
              onTap: () =>
                  game.edit(() => lab.pinned = lab.pinned == row ? null : row),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '#${row + 1} ${op.op.label}',
                    style: TextStyle(
                      color: lab.row == row ? _blue : _ink,
                      fontWeight: lab.row == row
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Semantics(
                button: true,
                label:
                    'Operation ${row + 1}, ticks ${op.start + 1} through ${op.end}, result ${op.result}',
                onTap: () => game.edit(() {
                  lab.pinned = row;
                  lab.seek(op.start);
                }),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => game.edit(() {
                    lab.pinned = row;
                    lab.seek(
                      (details.localPosition.dx / box.maxWidth * plan.ticks)
                          .floor(),
                    );
                  }),
                  child: Row(
                    children: [
                      for (int t = 0; t < plan.ticks; t++)
                        Expanded(
                          child: Container(
                            height: t == lab.tick ? 32 : 20,
                            margin: const EdgeInsets.symmetric(horizontal: .45),
                            decoration: BoxDecoration(
                              color: _color(plan.phase(row, t)),
                              borderRadius: BorderRadius.circular(2),
                              border: t == lab.tick
                                  ? Border.all(color: _ink, width: 1.5)
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 46,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '${op.result}',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _key(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.square_rounded, size: 12, color: color),
      Text(' $label', style: const TextStyle(fontSize: 12, color: _muted)),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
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
                    Row(children: [for (final plan in lab.plans) _mode(plan)]),
                    viewport!,
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Illustrative ticks · simplified schematic, not to scale',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ),
                    Center(child: _controls()),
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
                    Wrap(
                      spacing: 10,
                      runSpacing: 5,
                      children: [
                        _key(_amber, 'Wait'),
                        _key(_blue, 'Issue'),
                        _key(_teal, 'Run'),
                        _key(const Color(0xff9aaac2), 'Ready'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text('Operation'),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text('Result'),
                          ),
                        ),
                      ],
                    ),
                    for (int i = 0; i < lab.code.length; i++) _row(i),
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
  Widget _line(String label, String a, String b, {bool selected = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        color: selected ? _panel : null,
        child: Row(
          children: [
            for (final text in [label, a, b])
              Expanded(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? _blue : _ink,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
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
            const Text(
              'Issue comparison',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Both plans admit up to four operations and start one per tick. In order waits for earlier operations to start. Windowed allows ready work to pass a blocked operation. Both retire results in order.',
              style: _body,
            ),
            _line('Strategy', a.mode.label, b.mode.label, selected: true),
            _line('Ticks', '${a.ticks}', '${b.ticks}'),
            _line('Slots used', '${a.utilization}%', '${b.utilization}%'),
            _line('Unused', '${a.unused}', '${b.unused}'),
            _line('Result', '${a.result}', '${b.result}'),
            const Text(
              'The model offers one issue slot per tick. The percentage counts ticks when an operation starts. An unused slot can coincide with work already in progress. Timing rules are illustrative.',
              style: _body,
            ),
            _line('Tick', a.mode.label, b.mode.label, selected: true),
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
