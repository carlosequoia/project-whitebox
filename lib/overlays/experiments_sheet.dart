import 'package:material_ui/material_ui.dart';

import '../explorer/cache_experiment.dart';
import '../explorer/simulation.dart';
import '../explorer/simulation_game.dart';

const _ink = Color(0xff102745);
const _blue = Color(0xff1858de);
const _pale = Color(0xffedf3fc);
const _caption = TextStyle(fontFamily: 'Roboto', color: _ink, height: 1.4);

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
    return Material(
      color: active ? _pale : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _apply(trace),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                child: Text(
                  trace.source.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: LinearProgressIndicator(
                  value: trace.last / traces.last.last,
                  color: active ? _blue : const Color(0xff7a99ce),
                  backgroundColor: const Color(0xffe2eaf7),
                  minHeight: 7,
                ),
              ),
              SizedBox(
                width: 105,
                child: Text(
                  '${trace.blockedMultiply} / ${trace.last}',
                  textAlign: TextAlign.end,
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: !selected
              ? _pale
              : access.hit
              ? const Color(0xff007567)
              : _blue,
          borderRadius: BorderRadius.circular(9),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Text(
            value == null ? 'Empty' : 'Line $value',
            key: ValueKey(value),
            style: TextStyle(
              color: selected ? Colors.white : _ink,
              fontWeight: FontWeight.bold,
            ),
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
      color: _ink,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Compare runs', style: heading)),
                IconButton(
                  tooltip: 'Close experiments',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              'X = ${current.input} · Predict ${current.predictTaken ? "taken" : "not taken"}',
              style: const TextStyle(color: _blue),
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
                  onPressed: () => _jump(current.loadReady),
                  child: Text('Load · ${current.loadReady}'),
                ),
                OutlinedButton(
                  onPressed: () => _jump(current.resolution),
                  child: Text('Branch · ${current.resolution}'),
                ),
              ],
            ),
            const Divider(),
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
                    showCheckmark: false,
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
                    child: Semantics(
                      label: 'Access ${i + 1}, line ${trace[i].line}',
                      selected: step == i,
                      child: InkWell(
                        onTap: () => setState(() => step = i),
                        child: Container(
                          alignment: Alignment.center,
                          height: 42,
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: step == i ? _ink : _pale,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${trace[i].line}',
                            style: TextStyle(
                              color: step == i ? Colors.white : _ink,
                            ),
                          ),
                        ),
                      ),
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
              style: const TextStyle(fontWeight: FontWeight.bold, color: _ink),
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
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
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
            const Divider(),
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
                      child: LinearProgressIndicator(
                        value: examples[w.index].last.hits / 8,
                        color: const Color(0xff007567),
                        minHeight: 7,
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
