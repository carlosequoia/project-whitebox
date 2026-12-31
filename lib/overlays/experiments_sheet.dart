import 'package:material_ui/material_ui.dart';

import '../explorer/cache_experiment.dart';
import '../explorer/simulation.dart';
import '../explorer/simulation_game.dart';
import 'cpu_theme.dart';

const _caption = TextStyle(fontFamily: mono, color: ink, height: 1.4);

class ExperimentsSheet extends StatefulWidget {
  const ExperimentsSheet({super.key, required this.game});
  final SimulationGame game;
  @override
  State<ExperimentsSheet> createState() => _ExperimentsSheetState();
}

class _ExperimentsSheetState extends State<ExperimentsSheet> {
  late final current = widget.game.run;
  late final traces = [
    for (final s in Source.values)
      CpuSimulation(
        source: s,
        input: current.input,
        predictTaken: current.predictTaken,
      ),
  ];
  late final opposite = CpuSimulation(
    source: current.source,
    input: current.input,
    predictTaken: !current.predictTaken,
  );
  late final examples = [for (final w in Workload.values) traceCache(w.lines)];
  Workload workload = Workload.reuse;
  int step = 0;

  void _apply(CpuSimulation choice) {
    widget.game.configure(
      source: choice.source,
      prediction: choice.predictTaken,
    );
    Navigator.pop(context);
  }

  void _jump(int index) {
    widget.game.seek(index.toDouble());
    Navigator.pop(context);
  }

  Widget _row(CpuSimulation trace) {
    final active = current.source == trace.source;
    return Semantics(
      selected: active,
      child: InkWell(
        onTap: () => _apply(trace),
        child: Container(
          decoration: BoxDecoration(
            color: active ? butter : panel,
            border: const Border(bottom: rule),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Row(
            children: [
              Icon(
                active ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 45,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    trace.source.label,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Expanded(
                child: LinearProgressIndicator(
                  value: trace.last / traces.last.last,
                  color: ink,
                  backgroundColor: panel,
                  minHeight: 6,
                ),
              ),
              SizedBox(
                width: 94,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text('${trace.blockedMultiply} / ${trace.last}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slot(int i, CacheAccess access) {
    final selected = i == access.slot;
    final value = access.slots[i];
    return Expanded(
      child: Semantics(
        selected: selected,
        child: Container(
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: !selected
                ? panel
                : access.hit
                ? mint
                : pink,
            border: Border.all(color: ink, width: selected ? 2 : 1),
            borderRadius: corners,
          ),
          child: KeyLabel(
            value == null ? 'Empty' : 'Line $value',
            icon: !selected
                ? null
                : access.hit
                ? Icons.done
                : Icons.close,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trace = examples[workload.index];
    final access = trace[step];
    final cost = (opposite.last - current.last).abs();
    final costLabel = cost == 1 ? 'one cycle' : '$cost cycles';
    final victim = access.victim;
    final event = access.hit
        ? 'Hit'
        : victim == null
        ? 'Miss'
        : 'Miss + eviction';
    final action = access.hit
        ? 'The line stays in place and becomes the most recently used.'
        : victim == null
        ? 'The requested line fills an empty slot.'
        : 'Replace line $victim, the least recently used line.';
    const heading = TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.bold,
      color: ink,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHeading(
              'Compare runs',
              Icons.compare_arrows,
              fill: panel,
              close: 'Close experiments',
            ),
            Text(
              'X = ${current.input} · Predict ${current.predictTaken ? "taken" : "not taken"}',
              style: const TextStyle(color: ink),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap a source to restart the run. Each row shows how many cycles MUL waited for its inputs out of the total elapsed cycles.',
              style: _caption,
            ),
            const SizedBox(height: 8),
            for (final t in traces) _row(t),
            const SizedBox(height: 8),
            Text(
              'With ${current.source.label}, predicting ${opposite.predictTaken ? "taken" : "not taken"} would ${current.mispredicted ? "save" : "add"} $costLabel. A misprediction discards the speculative result.',
              style: _caption,
            ),
            TextButton.icon(
              onPressed: () => _apply(opposite),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Try opposite prediction'),
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  style: keyStyle(raised: false),
                  onPressed: () => _jump(current.loadReady),
                  child: Text('Load · ${current.loadReady}'),
                ),
                OutlinedButton(
                  style: keyStyle(raised: false),
                  onPressed: () => _jump(current.resolution),
                  child: Text('Branch · ${current.resolution}'),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text('Cache lab', style: heading),
            const SizedBox(height: 6),
            const Text(
              'This separate example starts cold. Even lines map to set 0 and odd lines to set 1. Each set holds two lines and replaces its least recently used line when full.',
              style: _caption,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final w in Workload.values)
                  ChoiceChip(
                    label: Text(w.label),

                    selected: w == workload,
                    onSelected: (_) => setState(() {
                      workload = w;
                      step = 0;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (int i = 0; i < trace.length; i++)
                  Expanded(
                    child: StepCell(
                      '${trace[i].line}',
                      label: 'Access ${i + 1}, line ${trace[i].line}',
                      current: step == i,
                      onTap: () => setState(() => step = i),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (int set = 0; set < 2; set++)
              Row(
                children: [
                  Text('Set $set  '),
                  _slot(set * 2, access),
                  _slot(set * 2 + 1, access),
                ],
              ),
            const SizedBox(height: 6),
            Text(
              '$event · Line ${access.line} · ${access.hits}/${step + 1} hits',
              style: const TextStyle(fontWeight: FontWeight.bold, color: ink),
            ),
            Text(action, style: _caption),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Previous access',
                  onPressed: step == 0 ? null : () => setState(() => step--),
                  icon: const Icon(Icons.skip_previous),
                ),
                Text('${step + 1} / ${trace.length}'),
                Flexible(
                  child: FilledButton(
                    style: keyStyle(inset: 9, fill: panel),
                    onPressed: () =>
                        setState(() => step = (step + 1) % trace.length),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        step == trace.length - 1 ? 'Restart' : 'Next access',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'Hits across all eight accesses',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            for (final w in Workload.values)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    SizedBox(width: 90, child: Text(w.label)),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: ink),
                        ),
                        child: LinearProgressIndicator(
                          value: examples[w.index].last.hits / 8,
                          color: ink,
                          backgroundColor: panel,
                          minHeight: 7,
                        ),
                      ),
                    ),
                    Text('  ${examples[w.index].last.hits}/8'),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'A small teaching cache with illustrative timings. Real hardware uses different capacities and replacement policies.',
              style: _caption,
            ),
          ],
        ),
      ),
    );
  }
}
