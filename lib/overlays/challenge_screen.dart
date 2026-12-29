import 'package:material_ui/material_ui.dart';

import '../explorer/challenges.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _green = Color(0xff007566),
    _muted = Color(0xff536682),
    _panel = Color(0xfff1f6fd);
const _copy = TextStyle(
  fontFamily: 'Roboto',
  height: 1.4,
  color: _ink,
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
      onPressed: () => _change(game.run),
      icon: const Icon(Icons.play_arrow),
      label: const Text('Run'),
    );
    final reset = TextButton(
      onPressed: () => _change(game.reset),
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
            style: const TextStyle(fontWeight: FontWeight.bold, color: _muted),
          ),
        ),
      for (int i = 0; i < game.tiles.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: fixed
                ? Center(
                    child: Text(
                      game.tiles[i],
                      style: const TextStyle(
                        color: _muted,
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
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        minimumSize: const Size(0, 48),
                        backgroundColor: game.selected == i ? _blue : _panel,
                        foregroundColor: game.selected == i
                            ? Colors.white
                            : _ink,
                        side: const BorderSide(color: Color(0xffc4d6f3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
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

  Widget _score(String label, int cost, Color color) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: MediaQuery.textScalerOf(context).scale(14) > 18
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label $cost',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
              _bar(cost, color),
            ],
          )
        : Row(
            children: [
              SizedBox(
                width: 75,
                child: Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(child: _bar(cost, color)),
              SizedBox(
                width: 34,
                child: Text(
                  '$cost',
                  textAlign: TextAlign.end,
                  style: TextStyle(color: color),
                ),
              ),
            ],
          ),
  );

  Widget _bar(int cost, Color color) => LinearProgressIndicator(
    value: cost / _scale,
    minHeight: 8,
    color: color,
    backgroundColor: Colors.white,
  );

  int get _scale => game.result!.cost > game.baseline.cost
      ? game.result!.cost
      : game.baseline.cost;

  Widget _feedback(Trial trial) {
    final won = trial.cost <= puzzle.target;
    final color = won ? _green : _blue;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              '${won ? "Target met" : "Try again"} · ${trial.cost} ${puzzle.unit}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 16,
              ),
            ),
          ),
          _score('Initial', game.baseline.cost, _muted),
          _score('Yours', trial.cost, color),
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
              style: TextStyle(color: _green, fontWeight: FontWeight.bold),
            ),
          const Divider(height: 24),
          for (final (index, event) in trial.events.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${index + 1}. $event',
                style: const TextStyle(color: _ink, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
      title: const FittedBox(child: Text('Challenges')),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 18),
          child: Text(
            '${session.solved}/${session.challenges.length}',
            style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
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
              Wrap(
                spacing: 6,
                children: [
                  for (final (i, item) in session.challenges.indexed)
                    ChoiceChip(
                      label: Text(item.puzzle.label),
                      showCheckmark: false,
                      selected: i == session.index,
                      avatar: item.solved
                          ? const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: _green,
                            )
                          : null,
                      onSelected: (_) => _change(() => session.index = i),
                    ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(puzzle),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        puzzle.title,
                        style: const TextStyle(
                          fontSize: 19,
                          color: _ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(puzzle.task, style: _copy),
                      const SizedBox(height: 10),
                      Text(
                        'Target ≤ ${puzzle.target} ${puzzle.unit}  ·  Initial ${game.baseline.cost}',
                        style: const TextStyle(
                          color: _blue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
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
                          style: const TextStyle(color: _muted),
                        ),
                      const SizedBox(height: 10),
                      if (game.result case final trial?) _feedback(trial),
                      const SizedBox(height: 14),
                      const Text(
                        'Illustrative simulation. Scores describe this model only.',
                        style: TextStyle(color: _muted, fontSize: 12),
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
