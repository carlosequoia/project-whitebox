import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../explorer/workload.dart';
import '../explorer/workload_game.dart';
import 'orbit_viewport.dart';
import 'power_sheet.dart';
import 'instruction_screen.dart';
import 'workload_sheets.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

class WorkloadScreen extends StatefulWidget {
  const WorkloadScreen({
    super.key,
    this.live = false,
    this.program,
    this.onProgram,
    this.openSite,
  });
  final bool live;
  final List<Instruction>? program;
  final ValueChanged<List<Instruction>>? onProgram;
  final Widget Function(CoreSite)? openSite;
  @override
  State<WorkloadScreen> createState() => _WorkloadScreenState();
}

class _WorkloadScreenState extends State<WorkloadScreen> {
  late final game = WorkloadGame(live: widget.live);
  bool _reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce && !_reduced && game.clock.playing) game.toggle();
    _reduced = reduce;
  }

  late WorkloadRun baseline = WorkloadRun.preset(CpuPreset.rendering);
  late List<Instruction>? program = widget.program;

  void _save(List<Instruction> value) {
    program = value;
    widget.onProgram?.call(value);
  }

  Future<void> _inspect(CoreSite site) async {
    game.pauseEngine();
    try {
      await Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => widget.openSite!(site)));
    } finally {
      if (mounted) game.resumeEngine();
    }
  }

  Future<void> _lab() async {
    game.pauseEngine();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => InstructionScreen(program: program, onProgram: _save),
        ),
      );
      if (!mounted) return;
      // A loaded sandbox and the Lab share one sequence. Preserve the
      // current timeline when viewing a preset or leaving the code alone.
      final loaded = game.clock.run.code;
      final edited = program;
      if (loaded != null && edited != null && !listEquals(loaded, edited)) {
        game.setRun(WorkloadRun.sandbox(edited));
      }
    } finally {
      if (mounted) game.resumeEngine();
    }
  }

  Future<T?> _sheet<T>(Widget sheet) async {
    if (game.clock.playing) game.toggle();
    // Let the modal leave the semantics tree before replacing controls
    // (a single-operation run can disable the timeline entirely).
    Future<dynamic>? dismissed;
    final result = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: panel,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) {
        dismissed = ModalRoute.of(context)?.completed;
        return sheet;
      },
    );
    await dismissed;
    return result;
  }

  Future<void> _sandbox() async {
    final result = await _sheet<List<Instruction>>(
      InstructionEditor(program ?? sampleProgram),
    );
    if (result == null || !mounted) return;
    _save(result);
    game.setRun(WorkloadRun.sandbox(result));
  }

  Future<void> _compare() async {
    final result = await _sheet<WorkloadRun>(
      WorkloadComparison(baseline: baseline, current: game.clock.run),
    );
    if (result != null && mounted) baseline = result;
  }

  // The app bar stays mounted while the activity map changes. Read the
  // selection in itemBuilder so the checkmark and fill always agree.
  PopupMenuItem<T> _choice<T>(T value, String label, bool selected) =>
      PopupMenuItem<T>(
        value: value,
        padding: EdgeInsets.zero,
        child: Semantics(
          selected: selected,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: selected ? butter : panel,
            child: Row(
              children: [
                Icon(selected ? Icons.check : Icons.radio_button_off, size: 17),
                const SizedBox(width: 8),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
      );

  Widget _picker(WorkloadRun run) {
    final picker = PopupMenuButton<CpuPreset>(
      tooltip: 'Choose workload',
      onSelected: game.choose,
      itemBuilder: (_) => [
        for (final preset in CpuPreset.values)
          _choice(preset, preset.title, run.preset == preset),
      ],
      style: keyStyle(fill: sky, inset: 6, minimum: const Size(48, 42)),
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                run.title,
                style: const TextStyle(
                  fontFamily: mono,
                  color: ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const Icon(Icons.expand_more, size: 20),
        ],
      ),
    );
    final controls = [
      for (final mode in [WorkloadView.cache, WorkloadView.thermal])
        Semantics(
          selected: game.view == mode,
          child: TextButton(
            style: keyStyle(
              inset: 7,
              fontSize: 13,
              selected: game.view == mode,
            ),
            onPressed: () => game.toggleView(mode),
            child: Text(mode == WorkloadView.cache ? 'Cache map' : 'Heat'),
          ),
        ),
    ];
    if (MediaQuery.textScalerOf(context).scale(14) > 18) {
      return Column(
        children: [
          picker,
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: controls),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: picker),
        ...controls,
      ],
    );
  }

  Widget _key(Color color, String title) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 17,
        height: 17,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: ink),
          borderRadius: corners,
        ),
        child: color == WorkloadGame.idle
            ? null
            : Icon(
                color == WorkloadGame.active ? Icons.circle : Icons.remove,
                size: color == WorkloadGame.active ? 8 : 13,
                color: ink,
              ),
      ),
      const SizedBox(width: 4),
      Text(title, style: const TextStyle(color: ink, fontSize: 13)),
    ],
  );

  Widget _scale(MetricScale scale) => SizedBox(
    width: 112,
    height: 17,
    child: Stack(
      fit: StackFit.expand,
      children: [
        MetricBar(scale: scale, value: 1),
        // Increasing marks repeat the length cue used on the map.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < 5; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: SizedBox(
                  width: 3,
                  height: 2 + i * 2.5,
                  child: const ColoredBox(color: ink),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _legend(WorkloadFrame frame) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      spacing: 12,
      children: game.thermal
          ? [
              const Text(
                "Simulated heat",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text("Cool"),
              _scale(MetricScale.heat),
              const Text("Hot"),
            ]
          : game.view == WorkloadView.cache
          ? [
              const Text(
                'L1 | L2',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text('0'),
              _scale(MetricScale.cache),
              const Text('4+ touches'),
            ]
          : widget.live
          ? [
              _key(WorkloadGame.active, '${frame.runningThreads} active'),
              _key(WorkloadGame.waiting, '${frame.waitingThreads} waiting'),
              _key(
                WorkloadGame.idle,
                '${24 - frame.runningThreads - frame.waitingThreads} idle',
              ),
            ]
          : [
              _key(WorkloadGame.active, '${frame.active} active'),
              _key(WorkloadGame.waiting, '${frame.waiting} waiting'),
              _key(WorkloadGame.idle, '${frame.idle} idle'),
              const Text('× off', style: TextStyle(color: ink)),
            ],
    ),
  );

  String _readout(WorkloadClock clock) {
    final site = game.selected;
    final frame = clock.frame;
    if (site != null) {
      final id = site.core;
      if (id == null) {
        return '${site.name} is disabled. Its position is illustrative.';
      }
      final core = frame.cores[id];
      if (widget.live) {
        final band = game.heatTrace.band(clock.index, id);
        return 'CCD ${site.ccd + 1} · Core ${id + 1} · $band\n'
            'A ${core.threads.first.description}\nB ${core.threads.last.description}\n'
            '4 ticks L1 ${core.l1} L2 ${core.l2} L3 ${core.l3}';
      }
      final state = switch (core.activity) {
        Activity.idle => 'idle',
        Activity.memory => 'waiting for memory',
        Activity.dependency => 'waiting for an input',
        Activity.active => core.issued?.op.label ?? 'finishing work',
      };
      if (game.thermal) {
        final band = game.heatTrace.band(clock.index, id);
        return '${site.name} · Core ${id + 1}\n$state · $band in the model\nRelative heat only. No sensor data.';
      }
      final issued = core.issued;
      final result = clock.run.code != null && issued != null
          ? ' gives ${issued.result} after tick ${issued.end}'
          : '';
      return '${site.name} · Core ${id + 1}\n$state$result\nLast 4 ticks · L1 ${core.l1} · L2 ${core.l2} · L3 ${core.l3}';
    }
    if (widget.live) {
      final hint = game.thermal
          ? 'Relative heat · no sensors'
          : game.view == WorkloadView.cache
          ? 'L1 | L2 touches · last 4 ticks'
          : 'Threads A | B · tap to inspect';
      String totals(int i) =>
          'CCD ${i + 1}  ${frame.runningByDie[i]}/12 active  L3 ×${frame.l3[i]}';
      return '${totals(0)}\n${totals(1)}\n$hint';
    }
    if (game.thermal) {
      return 'Activity warms each region. Idle cores cool gradually. Bar lengths show relative heat in this model. No sensor data is used.';
    }
    if (game.view == WorkloadView.cache) {
      return 'Last 4 ticks · Left half L1, right half L2.\nL3 touches · CCD 1 = ${frame.l3[0]}   CCD 2 = ${frame.l3[1]}\nTap a site to inspect its cache activity.';
    }
    return frame.explanation;
  }

  Widget _panelView(WorkloadClock clock) {
    final frame = clock.frame;
    final small = MediaQuery.sizeOf(context).width < 375;
    final inspectedSite = widget.openSite == null ? null : game.selected;
    final tick = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        'Tick ${clock.index + 1} / ${clock.last + 1}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
    final fabric = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        'Fabric ↓${frame.reads} ↑${frame.returns}  I/O ${frame.io}',
        style: const TextStyle(fontSize: 13),
      ),
    );
    return Container(
      decoration: surface(),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: tick),
              Expanded(flex: 2, child: fabric),
            ],
          ),
          const SizedBox(height: 4),
          // Keep the projected sites still while a selection changes. Reserve
          // the same height for the overview and the per-core readout.
          SizedBox(
            height: widget.live ? (small ? 64 : 76) : 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(game.selected),
                    child: Text(
                      _readout(clock),
                      style: TextStyle(
                        fontFamily: mono,
                        fontSize: small ? 12 : 13,
                        height: 1.3,
                        color: ink,
                      ),
                    ),
                  ),
                ),
                if (inspectedSite != null && inspectedSite.core != null) ...[
                  const SizedBox(width: 5),
                  Align(
                    child: SizedBox(
                      width: small ? 83 : 98,
                      child: TextButton(
                        style: keyStyle(fill: sky, inset: 4, fontSize: 13),
                        onPressed: () => _inspect(inspectedSite),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.open_in_new, size: 16),
                            KeyLabel('Inspect #${inspectedSite.core! + 1}'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(
            height: 28,
            child: Slider(
              value: clock.index.toDouble(),
              max: clock.last == 0 ? 1 : clock.last.toDouble(),
              divisions: clock.last == 0 ? 1 : clock.last,
              semanticFormatterCallback: (v) => 'Tick ${v.round() + 1}',
              onChanged: clock.last == 0 ? null : (v) => game.seek(v.round()),
              activeColor: ink,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'First tick',
                  onPressed: () => game.seek(0),
                  icon: const Icon(Icons.first_page),
                ),
                IconButton(
                  tooltip: 'Previous tick',
                  onPressed: clock.index == 0
                      ? null
                      : () => game.seek(clock.index - 1),
                  icon: const Icon(Icons.skip_previous),
                ),
                FilledButton.icon(
                  style: keyStyle(fill: clock.playing ? mint : panel),
                  onPressed: game.toggle,
                  icon: Icon(
                    clock.playing
                        ? Icons.pause
                        : clock.ended
                        ? Icons.replay
                        : Icons.play_arrow,
                  ),
                  label: Text(
                    clock.playing
                        ? 'Pause'
                        : clock.ended
                        ? 'Replay'
                        : 'Play',
                  ),
                ),
                IconButton(
                  tooltip: 'Next tick',
                  onPressed: clock.index == clock.last
                      ? null
                      : () => game.seek(clock.index + 1),
                  icon: const Icon(Icons.skip_next),
                ),
                TextButton(
                  onPressed: game.changeSpeed,
                  child: Text(
                    '${clock.speed == .5 ? '0.5' : clock.speed.toInt()}×',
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
    backgroundColor: panel,
    appBar: AppBar(
      backgroundColor: panel,
      foregroundColor: ink,
      leadingWidth: 48,
      titleSpacing: 2,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: widget.live && MediaQuery.sizeOf(context).width < 385
            ? SizedBox(
                width: MediaQuery.textScalerOf(context).scale(76),
                child: const Text(
                  'Live activity',
                  maxLines: 2,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    height: 1.16,
                  ),
                ),
              )
            : Text(
                widget.live ? 'Live activity' : 'Workloads',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
      actions: [
        if (widget.openSite != null)
          PopupMenuButton<CoreSite>(
            tooltip: 'Choose a core',
            icon: const Icon(Icons.memory),
            onSelected: (site) {
              game.selected = site;
              sound.play(Cue.select);
              game.revision.value++;
            },
            itemBuilder: (_) => [
              for (final site in coreSites)
                if (site.core != null)
                  _choice(
                    site,
                    'CCD ${site.ccd + 1} · Core ${site.core! + 1}',
                    game.selected == site,
                  ),
            ],
          ),
        if (widget.live && MediaQuery.textScalerOf(context).scale(14) > 18)
          IconButton(
            tooltip: 'Power',
            onPressed: () =>
                _sheet<void>(PowerSheet(game.clock.run, game.clock.index)),
            icon: const Icon(Icons.bolt),
          )
        else if (widget.live)
          TextButton(
            onPressed: () =>
                _sheet<void>(PowerSheet(game.clock.run, game.clock.index)),
            style: keyStyle(fill: lavender, inset: 5, fontSize: 13),
            child: KeyLabel(
              'Power',
              icon: MediaQuery.sizeOf(context).width < 385 ? null : Icons.bolt,
            ),
          ),
        IconButton(
          tooltip: 'Reset View',
          onPressed: game.resetView,
          icon: const Icon(Icons.restart_alt),
        ),
        IconButton(
          tooltip: 'Read the activity map',
          onPressed: () => _sheet<void>(WorkloadGuide(live: widget.live)),
          icon: const Icon(Icons.help_outline),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 14, 6),
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: SizedBox(
                  // Keep core numbers legible when the window is very short.
                  height: bounds.maxHeight.clamp(
                    widget.live &&
                            MediaQuery.textScalerOf(context).scale(14) <= 18
                        ? 410.0
                        : 590.0,
                    double.infinity,
                  ),
                  child: ValueListenableBuilder<int>(
                    valueListenable: game.revision,
                    child: OrbitViewport(
                      game: game,
                      label: 'Activity map, two compute dies with twelve enabled cores',
                      onReset: game.resetView,
                      onMove: game.move,
                      onTap: game.tap,
                    ),
                    builder: (_, _, viewport) {
                      final clock = game.clock;
                      return Column(
                        children: [
                          _picker(clock.run),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.live
                                  ? '12 cores · 24 threads · Simulated activity'
                                  : clock.run.preset?.description ??
                                        'Sandbox · Core 1 runs your sequence.',
                              style: const TextStyle(
                                fontFamily: mono,
                                fontSize: 14,
                                color: ink,
                              ),
                            ),
                          ),
                          Expanded(child: viewport!),
                          const FittedBox(
                            child: Text(
                              'Model only · simplified schematic, not to scale',
                              style: TextStyle(fontSize: 11, color: ink),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: _legend(clock.frame),
                          ),
                          _panelView(clock),
                          if (!widget.live)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  TextButton.icon(
                                    style: keyStyle(fill: sky),
                                    onPressed: _compare,
                                    icon: const Icon(Icons.compare_arrows),
                                    label: const Text('Compare'),
                                  ),
                                  const SizedBox(width: 5),
                                  TextButton.icon(
                                    style: keyStyle(fill: lavender),
                                    onPressed: _sandbox,
                                    icon: const Icon(Icons.code),
                                    label: const Text('Sandbox'),
                                  ),
                                  if (widget.onProgram != null)
                                    TextButton(
                                      style: keyStyle(fill: lavender),
                                      onPressed: _lab,
                                      child: const Text('Lab'),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
