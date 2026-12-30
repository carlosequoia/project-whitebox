import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../explorer/simulation.dart';
import '../explorer/simulation_game.dart';
import 'experiments_sheet.dart';
import 'policy_lab.dart';

const _ink = Color(0xff112b4b),
    _blue = Color(0xff155ae2),
    _panel = Color(0xffeef4fc);

class SimulationScreen extends StatefulWidget {
  const SimulationScreen({super.key, this.initialCycle = 0});
  final int initialCycle;
  @override
  State<SimulationScreen> createState() => _SimulationScreenState();
}

class _SimulationScreenState extends State<SimulationScreen> {
  late final game = SimulationGame()..seek(widget.initialCycle.toDouble());

  void _experiments() {
    if (game.run.playing) game.toggle();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => ExperimentsSheet(game: game),
    );
  }

  Future<void> _policies() async {
    if (game.run.playing) game.toggle();
    game.pauseEngine();
    try {
      final run = await Navigator.of(context).push<CpuSimulation>(
        MaterialPageRoute(builder: (_) => PolicyLab(game.run.source)),
      );
      if (mounted && run != null) {
        game.configure(
          input: run.input,
          source: run.source,
          prediction: run.predictTaken,
        );
        game.seek(run.resolution.toDouble());
      }
    } finally {
      if (mounted) game.resumeEngine();
    }
  }

  void _guide() {
    if (game.run.playing) game.toggle();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => const _Guide(),
    );
  }

  Widget _setup(CpuSimulation run) {
    final separate = MediaQuery.textScalerOf(context).scale(14) > 18;
    const label = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        'Core A finds X in',
        style: TextStyle(fontWeight: FontWeight.w600, color: _ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (separate) label,
        Row(
          children: [
            if (!separate) const Expanded(flex: 2, child: label),
            for (final s in Source.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(42, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      foregroundColor: s == run.source ? Colors.white : _ink,
                      backgroundColor: s == run.source ? _blue : _panel,
                    ),
                    onPressed: () => game.configure(source: s),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.label),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _setting(
                'X = ${run.input}',
                () => game.configure(input: run.input == 7 ? 4 : 7),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _setting(
                run.predictTaken ? 'Predict taken' : 'Predict not taken',
                () => game.configure(prediction: !run.predictTaken),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _setting(String text, VoidCallback onPressed) => TextButton.icon(
    style: TextButton.styleFrom(
      backgroundColor: _panel,
      foregroundColor: _ink,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    ),
    icon: const Icon(Icons.swap_horiz, size: 18),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(text)),
    onPressed: onPressed,
  );

  Widget _transport(CpuSimulation run) {
    final resolved = run.frame.branchTaken;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Cycle ${run.index} / ${run.last}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                ),
              ),
              if (resolved != null)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      resolved == run.predictTaken ? 'Correct' : 'Mispredicted',
                      style: TextStyle(
                        color: resolved == run.predictTaken
                            ? const Color(0xff007567)
                            : const Color(0xffb43748),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 60,
            child: SingleChildScrollView(
              key: ValueKey(run.frame),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  run.frame.caption,
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    color: _ink,
                    height: 1.3,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 32,
            child: Slider(
              label: 'Cycle ${run.index}',
              semanticFormatterCallback: (n) => 'Cycle ${n.round()}',
              value: run.index.toDouble(),
              divisions: run.last,
              max: run.last.toDouble(),
              onChanged: game.seek,
              activeColor: _blue,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Rewind to start',
                  onPressed: () => game.seek(0),
                  icon: const Icon(Icons.first_page),
                ),
                IconButton(
                  tooltip: 'Previous cycle',
                  onPressed: run.position > 0
                      ? () => game.seek(run.position.ceil() - 1.0)
                      : null,
                  icon: const Icon(Icons.skip_previous),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    minimumSize: const Size(105, 44),
                  ),
                  onPressed: game.toggle,
                  icon: Icon(run.playing ? Icons.pause : Icons.play_arrow),
                  label: Text(
                    run.playing
                        ? 'Pause'
                        : run.index == run.last
                        ? 'Replay'
                        : 'Play',
                  ),
                ),
                IconButton(
                  tooltip: 'Next cycle',
                  onPressed: run.index == run.last
                      ? null
                      : () => game.seek(run.index + 1.0),
                  icon: const Icon(Icons.skip_next),
                ),
                TextButton(
                  onPressed: game.changeSpeed,
                  child: Text(
                    '${run.speed == .5 ? '0.5' : run.speed.toInt()}×',
                  ),
                ),
              ],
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
      title: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Cycle simulator',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
      ),
      backgroundColor: Colors.white,
      foregroundColor: _ink,
      actions: [
        IconButton(
          tooltip: 'Policy lab',
          onPressed: _policies,
          icon: const Icon(Icons.insights),
        ),
        IconButton(
          tooltip: 'Compare workloads',
          onPressed: _experiments,
          icon: const Icon(Icons.science_outlined),
        ),
        IconButton(
          tooltip: 'How to read the simulator',
          onPressed: _guide,
          icon: const Icon(Icons.help_outline),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 530),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ValueListenableBuilder<int>(
              valueListenable: game.revision,
              child: AspectRatio(
                aspectRatio: SimulationGame.width / SimulationGame.height,
                child: GameWidget(game: game),
              ),
              builder: (_, _, diagram) => Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(child: _setup(game.run)),
                        // Let settings scroll out of the way on short phones
                        // while keeping cycle navigation within reach.
                        SliverLayoutBuilder(
                          builder: (_, constraints) {
                            final width = constraints.crossAxisExtent;
                            final minimum = width < 340 ? width * 1.10 : 360.0;
                            final available =
                                constraints.viewportMainAxisExtent -
                                constraints.precedingScrollExtent -
                                5;
                            return SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: SizedBox(
                                  height: available < minimum
                                      ? minimum
                                      : available,
                                  child: Center(child: diagram),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const FittedBox(
                    child: Text(
                      'Illustrative cycles • two cores • one cache line',
                      style: TextStyle(fontSize: 11, color: Color(0xff556981)),
                    ),
                  ),
                  const SizedBox(height: 5),
                  _transport(game.run),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Guide extends StatelessWidget {
  const _Guide();
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Try a prediction',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'The example uses pseudocode. LD means load, BGT means branch if greater than, and R1–R4 are example registers. Zen 5 runs x86-64 instructions.',
            style: TextStyle(fontFamily: 'Roboto', height: 1.45, color: _ink),
          ),
          for (final entry in const [
            (
              '1  Change the load',
              'Both cores read X. Choose the closest copy for Core A. Core B starts cold. A green cache holds the line. Try RAM and L1 and compare how long MUL waits.',
            ),
            (
              '2  Follow the instructions',
              'Core A loads X into R1. An independent ADD makes R2 = 5. MUL needs both registers. After decode, dispatch puts work in the scheduler. Waiting means an operand is missing. Ready results can feed other instructions before retiring in order.',
            ),
            (
              '3  Check the branch',
              'BGT asks whether R3 = X × 5 exceeds 30. Taken skips to SUB and sets R4 = 4. Otherwise ADD sets R4 = 6. Switch X or the prediction and watch the incorrect path flush.',
            ),
            (
              '4  Watch the store',
              'Core A stores R4 at X. Before writing, it invalidates the other copy and waits for acknowledgement. Core B then reads the updated value from the owner.',
            ),
            (
              '5  Compare cycles',
              'Drag the timeline or step backward. Amber rows are speculative. A crossed-out instruction was flushed. Colored bars show earlier stages. Use the flask to compare runs or explore cache replacement. Changing a setting restarts the run. A tick is one model step. Actual Zen 5 widths, protocols and latencies differ.',
            ),
          ]) ...[
            const SizedBox(height: 14),
            Text(
              entry.$1,
              style: const TextStyle(color: _blue, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              entry.$2,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 15,
                height: 1.45,
                color: _ink,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
