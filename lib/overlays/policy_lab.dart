import 'package:material_ui/material_ui.dart';

import '../explorer/cache_experiment.dart';
import '../explorer/predictor.dart';
import '../explorer/simulation.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _panel = Color(0xffeff5fe);
const _title = TextStyle(
  color: _ink,
  fontWeight: FontWeight.bold,
  fontSize: 17,
);
const _body = TextStyle(
  fontFamily: 'Roboto',
  height: 1.4,
  color: _ink,
  fontSize: 15,
);

class PolicyLab extends StatefulWidget {
  const PolicyLab(this.source, {super.key});
  final Source source;
  @override
  State<PolicyLab> createState() => _PolicyState();
}

class _PolicyState extends State<PolicyLab> {
  late final study = BranchStudy(widget.source);
  List<int> inputs = [...PatternRun.loop.inputs],
      lines = [...Workload.conflict.lines];
  int trial = 3, access = 3;
  Predictor policy = Predictor.counter;

  Widget _strip(
    List<String> labels,
    int cursor,
    ValueChanged<int> tap, {
    List<bool>? hits,
  }) => Row(
    children: [
      for (final (i, label) in labels.indexed)
        Expanded(
          child: Semantics(
            selected: i == cursor,
            button: true,
            label: 'Step ${i + 1}',
            child: InkWell(
              onTap: () => tap(i),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: hits == null
                      ? _panel
                      : hits[i]
                      ? const Color(0xffc3f1de)
                      : const Color(0xffffdfb0),
                  border: Border.all(
                    color: cursor == i ? _blue : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: FittedBox(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _branches() {
    final histories = [
      for (final p in Predictor.values) study.trace(p, inputs),
    ];
    final event = histories[policy.index][trial], run = event.run;
    return _page([
      const Text('Train a prediction rule', style: _title),
      Text(
        'Each run loads X from ${widget.source.label}. The branch is taken when 5 × X exceeds 30. Only prediction history carries over.',
        style: _body,
      ),
      Wrap(
        spacing: 4,
        children: [
          for (final preset in PatternRun.values)
            TextButton(
              onPressed: () => setState(() => inputs = [...preset.inputs]),
              child: Text(preset.label),
            ),
        ],
      ),
      const Text('Tap X to switch between 4 and 7.', style: _body),
      _strip(
        [for (final x in inputs) '$x'],
        trial,
        (i) => setState(() {
          inputs[i] = inputs[i] == 7 ? 4 : 7;
          trial = i;
        }),
      ),
      const Text(
        'Tap a prediction to inspect it. T means taken, N means fall-through. A cross marks a miss.',
        style: _body,
      ),
      for (final (i, history) in histories.indexed) ...[
        const SizedBox(height: 10),
        Text(
          '${Predictor.values[i].label} · ${history.where((e) => !e.run.mispredicted).length}/8 correct',
          style: TextStyle(
            color: policy.index == i ? _blue : _ink,
            fontWeight: FontWeight.bold,
          ),
        ),
        _strip(
          [
            for (final e in history)
              '${e.run.predictTaken ? "T" : "N"}${e.run.mispredicted ? "×" : ""}',
          ],
          policy.index == i ? trial : -1,
          (index) => setState(() {
            policy = Predictor.values[i];
            trial = index;
          }),
          hits: [for (final e in history) !e.run.mispredicted],
        ),
      ],
      const SizedBox(height: 12),
      Text('Run ${trial + 1} · ${policy.label}', style: _title),
      Text(switch (policy) {
        Predictor.counter =>
          'Counter ${event.before} → ${event.after}. It starts at 2. Values 2–3 predict taken. Taken increments it and fall-through decrements it within 0–3.',
        Predictor.last =>
          'Start with taken. The next guess copies the last outcome.',
        Predictor.fixed => 'This prediction stays taken after every outcome.',
      }, style: _body),
      Text(run.cycles[run.resolution].caption, style: _body),
      FilledButton(
        onPressed: () => Navigator.pop(context, run),
        child: const Text('Inspect resolution'),
      ),
    ]);
  }

  Widget _cache() => _page([
    const Text('Which line gets evicted?', style: _title),
    const Text(
      'Two slots hold even lines and two hold odd lines. Both policies start empty. Tap a line to change it and a result to inspect that access.',
      style: _body,
    ),
    Wrap(
      children: [
        for (final preset in Workload.values)
          TextButton(
            onPressed: () => setState(() => lines = [...preset.lines]),
            child: Text(preset.label),
          ),
      ],
    ),
    _strip(
      [for (final line in lines) '$line'],
      access,
      (i) => setState(() {
        lines[i] = (lines[i] + 1) % 8;
        access = i;
      }),
    ),
    for (final policy in Replacement.values)
      _cacheResults(policy, traceCache(lines, policy: policy)),
    const Text(
      'LRU evicts the least recently used line. FIFO evicts the oldest arrival, even if it was just read. Try Conflict and study access 4.',
      style: _body,
    ),
  ]);

  Widget _cacheResults(Replacement rule, List<CacheAccess> trace) {
    final event = trace[access];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Text(
          '${rule.name.toUpperCase()} · ${trace.last.hits}/8 hits',
          style: _title,
        ),
        _strip(
          [for (final a in trace) a.hit ? 'H' : 'M'],
          access,
          (i) => setState(() => access = i),
          hits: [for (final a in trace) a.hit],
        ),
        Text(
          '#${access + 1} · Line ${event.line} · ${event.hit
              ? "Hit"
              : event.victim == null
              ? "Fill empty slot"
              : "Evict ${event.victim}"}',
          style: _body,
        ),
        Text(
          'Even [${event.slots.take(2).map((s) => s ?? "–").join(", ")}]   Odd [${event.slots.skip(2).map((s) => s ?? "–").join(", ")}]',
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _page(List<Widget> items) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...items,
        const SizedBox(height: 14),
        const Text(
          'Teaching models only. The processor’s actual policies may differ.',
          style: _body,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        title: const Text('Policy lab'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Branches'),
            Tab(text: 'Cache'),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TabBarView(children: [_branches(), _cache()]),
          ),
        ),
      ),
    ),
  );
}
