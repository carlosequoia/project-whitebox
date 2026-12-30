import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../explorer/workload.dart';
import '../explorer/workload_game.dart';
import 'orbit_viewport.dart';
import 'power_sheet.dart';
import 'instruction_screen.dart';
import 'workload_sheets.dart';

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _muted = Color(0xff536682),
    _panel = Color(0xfff1f6fd);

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
      backgroundColor: Colors.white,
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

  Widget _picker(WorkloadRun run) {
    final picker = PopupMenuButton<CpuPreset>(
      tooltip: 'Choose workload',
      initialValue: run.preset,
      onSelected: game.choose,
      itemBuilder: (_) => [
        for (final preset in CpuPreset.values)
          PopupMenuItem(value: preset, child: Text(preset.title)),
      ],
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  run.title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const Icon(Icons.expand_more, color: _blue, size: 20),
          ],
        ),
      ),
    );
    final controls = [
      for (final mode in [WorkloadView.cache, WorkloadView.thermal])
        Padding(
          padding: const EdgeInsets.only(left: 5),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              foregroundColor: game.view == mode ? Colors.white : _blue,
              backgroundColor: game.view == mode ? _ink : _panel,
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
    children: [
      Icon(Icons.square_rounded, color: color, size: 14),
      const SizedBox(width: 4),
      Text(title, style: const TextStyle(color: _ink, fontSize: 13)),
    ],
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
              Row(
                children: [
                  for (final color in WorkloadGame.heatRamp)
                    Container(width: 16, height: 12, color: color),
                ],
              ),
              const Text("Hot"),
            ]
          : game.view == WorkloadView.cache
          ? [
              const Text(
                'L1 | L2',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text('0'),
              Row(
                children: [
                  for (final color in WorkloadGame.ramp)
                    Container(width: 20, height: 12, color: color),
                ],
              ),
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
              const Text('× off', style: TextStyle(color: _muted)),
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
            'A  ${core.threads.first.description}    B  ${core.threads.last.description}\n'
            '4 ticks · L1 ${core.l1}   L2 ${core.l2}   L3 ${core.l3}';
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
          ? 'Relative heat only. No sensor data.'
          : game.view == WorkloadView.cache
          ? 'L1 and L2 touches over four ticks.'
          : 'Each core shows threads A | B. Tap to inspect.';
      return 'Active threads   CCD 1  ${frame.runningByDie[0]}/12   CCD 2  ${frame.runningByDie[1]}/12\n'
          'L3 touches        CCD 1  ${frame.l3[0]}        CCD 2  ${frame.l3[1]}\n$hint';
    }
    if (game.thermal) {
      return 'Activity warms each region. Idle cores cool gradually. Colors show relative heat in this model. No sensor data is used.';
    }
    if (game.view == WorkloadView.cache) {
      return 'Last 4 ticks · Left half L1, right half L2.\nL3 touches · CCD 1 = ${frame.l3[0]}   CCD 2 = ${frame.l3[1]}\nTap a site to inspect its cache activity.';
    }
    return frame.explanation;
  }

  Widget _panelView(WorkloadClock clock) {
    final frame = clock.frame;
    return Container(
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Tick ${clock.index + 1} / ${clock.last + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _blue,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  child: Text(
                    'Fabric ↓${frame.reads} ↑${frame.returns}  I/O ${frame.io}',
                    style: const TextStyle(fontSize: 13, color: _ink),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 60,
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _readout(clock),
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 14,
                    height: 1.32,
                    color: _ink,
                  ),
                ),
              ),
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
              activeColor: _blue,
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
                  style: FilledButton.styleFrom(backgroundColor: _blue),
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
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
      title: FittedBox(
        child: Text(
          widget.live ? 'Live activity' : 'Workloads',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
      actions: [
        if (widget.openSite != null)
          PopupMenuButton<CoreSite>(
            tooltip: 'Choose a core',
            icon: const Icon(Icons.memory),
            onSelected: (site) {
              game.selected = site;
              game.revision.value++;
            },
            itemBuilder: (_) => [
              for (final site in coreSites)
                if (site.core != null)
                  PopupMenuItem(
                    value: site,
                    child: Text('CCD ${site.ccd + 1} · Core ${site.core! + 1}'),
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
            child: const Text('Power'),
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
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: SizedBox(
                  // Keep core numbers legible when the window is very short.
                  height: bounds.maxHeight.clamp(
                    widget.live &&
                            MediaQuery.textScalerOf(context).scale(14) <= 18
                        ? 420.0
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
                                fontFamily: 'Roboto',
                                fontSize: 14,
                                color: _muted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                viewport!,
                                if (widget.openSite != null &&
                                    game.selected?.core != null)
                                  Align(
                                    alignment: Alignment.topRight,
                                    child: FilledButton.icon(
                                      onPressed: () => _inspect(game.selected!),
                                      icon: const Icon(
                                        Icons.open_in_new,
                                        size: 16,
                                      ),
                                      label: Text(
                                        'Inspect #${game.selected!.core! + 1}',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const FittedBox(
                            child: Text(
                              'Model only · simplified schematic, not to scale',
                              style: TextStyle(fontSize: 11, color: _muted),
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
                                    onPressed: _compare,
                                    icon: const Icon(Icons.compare_arrows),
                                    label: const Text('Compare'),
                                  ),
                                  const SizedBox(width: 16),
                                  TextButton.icon(
                                    onPressed: _sandbox,
                                    icon: const Icon(Icons.code),
                                    label: const Text('Sandbox'),
                                  ),
                                  if (widget.onProgram != null)
                                    TextButton(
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
