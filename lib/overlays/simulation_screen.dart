import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../explorer/simulation.dart';
import '../explorer/simulation_game.dart';
import 'experiments_sheet.dart';
import 'policy_lab.dart';
import 'cpu_theme.dart';
import 'playback_controls.dart';

class SimulationScreen extends StatefulWidget {
  const SimulationScreen({super.key, this.initialCycle = 0});
  final int initialCycle;
  @override
  State<SimulationScreen> createState() => _SimulationScreenState();
}

class _SimulationScreenState extends State<SimulationScreen> {
  late final game = SimulationGame()..seek(widget.initialCycle.toDouble());
  final _diagramScroll = ScrollController();
  bool _canJump = false;

  bool _measureDiagram(ScrollMetricsNotification event) {
    if (event.depth != 0) return false;
    final overflow = event.metrics.maxScrollExtent > .5;
    if (mounted && overflow != _canJump) setState(() => _canJump = overflow);
    return false;
  }

  @override
  void dispose() {
    _diagramScroll.dispose();
    super.dispose();
  }

  void _jump(bool toRows) {
    if (!_diagramScroll.hasClients) return;
    final position = _diagramScroll.position;
    final target = toRows ? position.maxScrollExtent : position.minScrollExtent;
    if (MediaQuery.disableAnimationsOf(context)) {
      _diagramScroll.jumpTo(target);
    } else {
      _diagramScroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  // Share the caption row so the cache legend stays in view on short phones.
  Widget _jumpButton() => SizedBox(
    width: 60,
    height: 48,
    child: ListenableBuilder(
      listenable: _diagramScroll,
      builder: (context, _) {
        final position = _diagramScroll.hasClients
            ? _diagramScroll.position
            : null;
        final atRows =
            position != null &&
            position.hasContentDimensions &&
            position.pixels > position.maxScrollExtent / 2;
        return Tooltip(
          message: atRows ? 'Show cache and settings' : 'Show instruction rows',
          child: TextButton(
            style: keyStyle(raised: false, inset: 4, fontSize: 12),
            onPressed: () => _jump(!atRows),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    atRows ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 14,
                  ),
                  Text(atRows ? 'Setup' : 'Rows'),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  String _unit(Unit unit) => switch (unit) {
    Unit.coreA => 'Core A',
    Unit.coreB => 'Core B',
    Unit.l1a => 'L1 A',
    Unit.l2a => 'L2 A',
    Unit.l3a => 'L3 A',
    Unit.l1b => 'L1 B',
    Unit.l2b => 'L2 B',
    Unit.l3b => 'L3 B',
    Unit.ram => 'RAM',
    Unit.fabric => 'fabric',
  };

  // Read the same snapshot that the Canvas displays. Only the semantics
  // wrapper changes on a new cycle, so the Flame view stays mounted.
  String _describe(CpuSimulation run) {
    final frame = run.frame;
    String core(String name, LineState state, List<int?> cache) =>
        'Core $name ${state.name}, '
        'L1 ${cache[0] ?? "empty"}, L2 ${cache[1] ?? "empty"}, L3 ${cache[2] ?? "empty"}.';
    final summary = StringBuffer('Cycle ${run.index}. RAM ${frame.memory}. ')
      ..write(core('A', frame.first, frame.aCache))
      ..write(' ')
      ..write(core('B', frame.second, frame.bCache));
    for (final transfer in frame.transfers) {
      final action = switch (transfer.kind) {
        Packet.request => 'Read',
        Packet.data => 'Data',
        Packet.invalidate => 'Invalidate',
        Packet.ack => 'Acknowledgement',
      };
      summary.write(
        ' $action from ${_unit(transfer.from)} to ${_unit(transfer.to)}.',
      );
    }
    for (final op in Op.values) {
      final state = frame.states[op.index];
      if (state == StateAtCycle.idle) continue;
      final label = switch (op) {
        Op.add => 'ADD R2',
        Op.fall => 'ADD R4',
        _ => op.code.split(' ').first,
      };
      final stage = frame.isSpeculative(op) && state == StateAtCycle.ready
          ? 'speculative'
          : state.name;
      summary.write(' $label $stage');
      if (frame.values[op.index] case final value?) {
        if (op == Op.branch) {
          summary.write(frame.branchTaken! ? ', taken' : ', not taken');
        } else {
          summary.write(', value $value');
        }
      }
      summary.write('.');
    }
    return summary.toString();
  }

  void _experiments() {
    if (game.run.playing) game.toggle();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: panel,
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
      backgroundColor: panel,
      builder: (_) => const _Guide(),
    );
  }

  Widget _setup(CpuSimulation run) {
    final separate = MediaQuery.textScalerOf(context).scale(14) > 18;
    final narrow = !separate && MediaQuery.sizeOf(context).width < 380;
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        narrow ? 'X source' : 'Core A finds X in',
        semanticsLabel: 'Core A finds X in',
        style: const TextStyle(fontWeight: FontWeight.w600, color: ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (separate) label,
        Row(
          children: [
            if (!separate) Expanded(flex: narrow ? 2 : 3, child: label),
            for (final s in Source.values)
              Expanded(
                child: Semantics(
                  selected: s == run.source,
                  child: TextButton(
                    style: keyStyle(
                      raised: false,
                      selected: s == run.source,
                      inset: 4,
                      minimum: const Size.square(48),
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
    style: keyStyle(inset: 5, raised: false),
    icon: const Icon(Icons.swap_horiz, size: 18),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(text)),
    onPressed: onPressed,
  );

  Widget _transport(CpuSimulation run, bool compact) {
    final fontSize = compact ? 13.0 : 14.0;
    final lineHeight = (MediaQuery.textScalerOf(context).scale(fontSize) * 1.3)
        .ceilToDouble();
    final lines = ((compact ? 52 : 60) / lineHeight).round().clamp(2, 3);
    final resolved = run.frame.branchTaken;
    final correct = resolved == run.predictTaken;
    final result = correct ? 'Correct' : 'Mispredicted';
    final icon = correct ? Icons.check : Icons.close;
    final fill = correct ? mint : pink;
    final slider = SizedBox(
      height: 32,
      child: Slider(
        label: 'Cycle ${run.index}',
        semanticFormatterCallback: (n) => 'Cycle ${n.round()}',
        value: run.index.toDouble(),
        divisions: run.last,
        max: run.last.toDouble(),
        onChanged: game.seek,
        activeColor: ink,
      ),
    );
    final cycle = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        'Cycle ${run.index} / ${run.last}',
        style: TextStyle(
          fontSize: compact ? 13 : 15,
          fontWeight: FontWeight.bold,
          color: ink,
        ),
      ),
    );
    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
          : const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: surface(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Keep the slider stationary as the branch resolves. On short
          // screens this row frees enough height to see both cache chains.
          Row(
            children: [
              if (compact) ...[
                SizedBox(width: 104, child: cycle),
                Expanded(child: slider),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: resolved == null
                      ? null
                      : Tooltip(
                          message: result,
                          child: DecoratedBox(
                            decoration: surface(fill),
                            child: Icon(icon, size: 16),
                          ),
                        ),
                ),
              ] else ...[
                Expanded(child: cycle),
                if (resolved != null)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: StatusTag(result, icon: icon, fill: fill),
                    ),
                  ),
              ],
            ],
          ),
          if (!compact) const SizedBox(height: 5),
          SizedBox(
            height: (lines * lineHeight + 1).clamp(48.0, 96.0),
            child: Row(
              children: [
                Expanded(
                  child: ReadoutScroll(
                    key: ValueKey(run.frame),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        run.frame.caption,
                        style: TextStyle(
                          fontFamily: mono,
                          color: ink,
                          height: 1.3,
                          fontSize: fontSize,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_canJump) _jumpButton(),
              ],
            ),
          ),
          if (!compact) slider,
          PlaybackControls(
            cycles: true,
            playing: run.playing,
            ended: run.index == run.last,
            speed: run.speed,
            onFirst: () => game.seek(0),
            onPrevious: run.position > 0
                ? () => game.seek(run.position.ceil() - 1.0)
                : null,
            onPlay: game.toggle,
            onNext: run.index == run.last
                ? null
                : () => game.seek(run.index + 1.0),
            onSpeed: game.changeSpeed,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).vertical;
    final compact = height < 700;
    return Scaffold(
      backgroundColor: panel,
      appBar: AppBar(
        toolbarHeight: compact ? 48 : kToolbarHeight,
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Cycle simulator',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
          ),
        ),
        backgroundColor: panel,
        foregroundColor: ink,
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
              padding: EdgeInsets.fromLTRB(
                12,
                compact ? 0 : 4,
                12,
                compact ? 2 : 4,
              ),
              child: ValueListenableBuilder<int>(
                valueListenable: game.revision,
                child: AspectRatio(
                  aspectRatio: SimulationGame.width / SimulationGame.height,
                  child: GameWidget(game: game),
                ),
                builder: (_, _, diagram) => Column(
                  children: [
                    Expanded(
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: _measureDiagram,
                        child: CustomScrollView(
                          controller: _diagramScroll,
                          slivers: [
                            SliverToBoxAdapter(child: _setup(game.run)),
                            // Let settings scroll out of the way on short phones
                            // while keeping cycle navigation within reach.
                            SliverLayoutBuilder(
                              builder: (_, constraints) {
                                // On a 320 × 480 phone the fold falls between
                                // the transfer legend and the row headings.
                                final minimum = compact ? 320.0 : 360.0;
                                final gap = compact ? 2.0 : 5.0;
                                final available =
                                    constraints.viewportMainAxisExtent -
                                    constraints.precedingScrollExtent -
                                    gap;
                                return SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.only(top: gap),
                                    child: SizedBox(
                                      height: available < minimum
                                          ? minimum
                                          : available,
                                      child: Center(
                                        child: Semantics(
                                          label: 'Cache transfers and instruction states for Core A',
                                          value: _describe(game.run),
                                          image: true,
                                          child: diagram,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(
                      height: 18,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Illustrative cycles • two cores • one cache line',
                          style: TextStyle(fontSize: 11, color: ink),
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 5),
                    _transport(game.run, compact),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
          const SheetHeading(
            'Try a prediction',
            Icons.help_outline,
            fill: panel,
            close: 'Close simulator guide',
          ),
          const SizedBox(height: 8),
          const Text(
            'The example uses pseudocode. LD means load, ST means store and BGT means branch if greater than. R1–R4 are example registers. Zen 5 runs x86-64 instructions.',
            style: TextStyle(fontFamily: mono, height: 1.45, color: ink),
          ),
          for (final entry in const [
            (
              '1  Change the load',
              'Both cores read X. Choose the closest copy for Core A. Core B starts cold. An underline beneath a cache label means it holds the line. A cross marks a lookup miss. Try RAM and L1 and compare how long MUL waits.',
            ),
            (
              '2  Follow the instructions',
              'The bar beside CORE A shows how many of the seven instructions are running. Core A loads X into R1. An independent ADD makes R2 = 5. MUL needs both registers. After decode, dispatch puts work in the scheduler. Waiting means an operand is missing. Ready results can feed other instructions before retiring in order.',
            ),
            (
              '3  Check the branch',
              'BGT checks whether R3 = X × 5 exceeds 30. The two R4 rows are alternative paths. Taken chooses SUB for 4. Fall-through chooses ADD for 6. Only one path retires and feeds ST.',
            ),
            (
              '4  Watch the store',
              'In this model, ST retires before Core B can see the new X. Core B invalidates its copy and acknowledges the request. Core A then updates its line and supplies the new value when B reads again.',
            ),
            (
              '5  Compare cycles',
              'Drag the timeline or step backward. A ? marks speculative work. A crossed-out instruction was flushed. The marks in the Cycles column show earlier stages. The vertical line tracks the current cycle. Use the flask to compare runs or explore cache replacement. Changing a setting restarts the run. A tick is one model step. Actual Zen 5 widths, protocols and latencies differ.',
            ),
          ]) ...[
            const SizedBox(height: 14),
            Text(
              entry.$1,
              style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              entry.$2,
              style: const TextStyle(
                fontFamily: mono,
                fontSize: 15,
                height: 1.45,
                color: ink,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
