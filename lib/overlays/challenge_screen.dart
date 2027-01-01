import 'package:material_ui/material_ui.dart';

import '../explorer/challenges.dart';
import '../audio/sound.dart';
import 'cpu_theme.dart';

const _copy = TextStyle(
  fontFamily: mono,
  height: 1.4,
  color: ink,
  fontSize: 15,
);

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, required this.session, this.onChanged});
  final VoidCallback? onChanged;
  final ChallengeSession session;
  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  ChallengeSession get session => widget.session;
  Challenge get game => session.current;
  Puzzle get puzzle => game.puzzle;

  void _change(VoidCallback action) {
    setState(action);
    widget.onChanged?.call();
  }

  Widget _controls() {
    final run = FilledButton.icon(
      onPressed: () {
        _change(game.run);
        sound.play(
          game.result!.cost <= puzzle.target ? Cue.complete : Cue.retry,
        );
      },
      icon: const Icon(Icons.play_arrow),
      label: const Text('Run'),
    );
    final reset = TextButton(
      onPressed: () {
        sound.play(Cue.reset);
        _change(game.reset);
      },
      child: const Text('Reset order'),
    );
    if (MediaQuery.textScalerOf(context).scale(14) > 18) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [run, reset],
      );
    }
    return Row(
      children: [
        Expanded(child: run),
        reset,
      ],
    );
  }

  Widget _strip({bool fixed = false}) => Row(
    children: [
      if (puzzle == Puzzle.slots)
        SizedBox(
          width: 18,
          child: Text(
            fixed ? 'A' : 'B',
            style: const TextStyle(fontWeight: FontWeight.bold, color: ink),
          ),
        ),
      for (int i = 0; i < game.tiles.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: fixed
                ? Center(
                    child: Text(
                      game.tiles[i],
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                : Semantics(
                    label: 'Position ${i + 1}',
                    selected: game.selected == i,
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => game.tap(i));
                        if (game.selected == null) widget.onChanged?.call();
                      },
                      style: keyStyle(
                        minimum: const Size(0, 56),
                        inset: 2,
                        fill: puzzle == Puzzle.slots ? lavender : sky,
                        selected: game.selected == i,
                        fontSize: 17,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(game.tile(i)),
                      ),
                    ),
                  ),
          ),
        ),
    ],
  );

  Widget _score(String label, int cost, MetricScale? scale) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Row(
      children: [
        Flexible(
          flex: 2,
          fit: FlexFit.tight,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: MetricBar(
            scale: scale,
            value: cost / _scale,
            height: 14,
            label: '$label, $cost ${puzzle.unit}',
          ),
        ),
        SizedBox(
          width: 42,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text('$cost'),
          ),
        ),
      ],
    ),
  );

  int get _scale => game.result!.cost > game.baseline.cost
      ? game.result!.cost
      : game.baseline.cost;

  Widget _feedback(Trial trial) {
    final won = trial.cost <= puzzle.target;
    final delta = trial.cost - game.baseline.cost;
    final unit = delta.abs() != 1
        ? puzzle.unit
        : switch (puzzle) {
            Puzzle.latency => 'tick',
            Puzzle.locality => 'miss',
            Puzzle.slots => 'step',
          };
    final color = won ? mint : pink;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: surface(panel, true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: StatusTag(
              '${won ? "Target met" : "Try again"} · ${trial.cost} ${puzzle.unit}',
              icon: won ? Icons.task_alt : Icons.refresh,
              fill: color,
            ),
          ),
          _score('Initial', game.baseline.cost, null),
          _score(
            'Yours',
            trial.cost,
            delta == 0
                ? null
                : delta < 0
                ? MetricScale.gain
                : MetricScale.loss,
          ),
          Text(
            delta == 0
                ? 'Same as initial'
                : 'Change  ${delta < 0 ? "−" : "+"}${delta.abs()} $unit',
            style: _copy,
          ),
          const SizedBox(height: 10),
          Text(puzzle.tip, style: _copy),
          if (won && session.solved < session.challenges.length)
            TextButton(
              onPressed: () => _change(
                () => session.index = session.challenges.indexWhere(
                  (g) => !g.solved,
                ),
              ),
              child: const Text('Next challenge'),
            ),
          if (session.solved == session.challenges.length)
            const Text(
              'All three targets met',
              style: TextStyle(color: ink, fontWeight: FontWeight.bold),
            ),
          const Divider(height: 24),
          for (final (index, event) in trial.events.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${index + 1}. $event',
                style: const TextStyle(color: ink, fontSize: 12),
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
      title: const FittedBox(child: Text('Challenges')),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 18),
          child: StatusTag(
            '${session.solved}/${session.challenges.length}',
            icon: Icons.emoji_events_outlined,
            fill: session.solved == session.challenges.length ? mint : lavender,
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 3),
                child: Row(
                  children: [
                    for (final (i, item) in session.challenges.indexed)
                      Expanded(
                        child: Semantics(
                          selected: i == session.index,
                          child: TextButton(
                            style: keyStyle(
                              selected: i == session.index,
                              fill: item.solved ? mint : panel,
                              inset: 5,
                            ),
                            onPressed: () => _change(() => session.index = i),
                            child: KeyLabel(
                              item.puzzle.label,
                              icon: item.solved
                                  ? Icons.check_circle
                                  : switch (item.puzzle) {
                                      Puzzle.latency => Icons.timer_outlined,
                                      Puzzle.locality =>
                                        Icons.grid_view_rounded,
                                      Puzzle.slots => Icons.call_split_rounded,
                                    },
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(puzzle),
                  padding: const EdgeInsets.fromLTRB(14, 6, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: surface(lavender, true),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(puzzle.title, style: titleStyle),
                            const SizedBox(height: 6),
                            Text(puzzle.task, style: copyStyle),
                            const Divider(height: 18),
                            Text(
                              'Target ≤ ${puzzle.target} ${puzzle.unit}  ·  Initial ${game.baseline.cost}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (puzzle == Puzzle.slots) _strip(fixed: true),
                      _strip(),
                      Text(
                        game.selected == null
                            ? 'Tap two tiles to swap them.'
                            : 'Choose a second tile to swap.',
                        style: _copy,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      _controls(),
                      if (game.best != null)
                        Text(
                          'Best ${game.best}  ·  Attempts ${game.attempts}',
                          style: const TextStyle(color: ink),
                        ),
                      const SizedBox(height: 10),
                      if (game.result case final trial?) _feedback(trial),
                      const SizedBox(height: 14),
                      const Text(
                        'Illustrative simulation. Scores describe this model only.',
                        style: TextStyle(color: ink, fontSize: 12),
                      ),
                    ],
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
