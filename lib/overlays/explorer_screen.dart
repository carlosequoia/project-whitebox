import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../explorer/data.dart';
import '../audio/sound.dart';
import '../explorer/learning.dart';
import '../explorer/scene.dart';
import '../explorer/workload.dart';
import 'instruction_screen.dart';
import 'lesson_screen.dart';
import 'orbit_viewport.dart';
import 'part_sheet.dart';
import 'process_sheet.dart';
import 'simulation_screen.dart';
import 'smt_screen.dart';
import 'specs_sheet.dart';
import 'workload_screen.dart';
import 'cpu_theme.dart';
import 'sound_sheet.dart';

class ExplorerScreen extends StatefulWidget {
  const ExplorerScreen({
    super.key,
    this.refined = false,
    this.learning,
    this.site,
    this.program,
  });
  final CoreSite? site;
  final InstructionProgram? program;
  final Learning? learning;
  final bool refined;
  @override
  State<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends State<ExplorerScreen> {
  late final scene = ExplorerScene(refined: widget.refined);

  @override
  void initState() {
    super.initState();
    if (widget.site case final site?) scene.openSite(site.ccd, site.site);
  }

  Widget _inspection(CoreSite site) => ExplorerScreen(
    refined: true,
    learning: learning,
    site: site,
    program: program,
  );

  bool get _inside =>
      scene.flow != null ||
      scene.selected != null ||
      scene.trace != null ||
      (widget.site == null && scene.trail.isNotEmpty);

  void _return() {
    if (_lighting) {
      setState(() => _lighting = false);
    } else if (_inside) {
      scene.back();
    } else if (widget.site != null) {
      Navigator.pop(context);
    } else if (scene.expanded) {
      scene.toggleLayers();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    scene.pixelRatio = MediaQuery.devicePixelRatioOf(context);
    scene.reducedMotion = _still || MediaQuery.disableAnimationsOf(context);
  }

  late final learning = widget.learning ?? Learning();
  late final program = widget.program ?? InstructionProgram();
  bool _lighting = false;
  bool _still = false;

  Widget _lightControls() => SizedBox(
    height: 48,
    child: Row(
      children: [
        if (!(ExplorerMotion.maybeOf(context)?.systemReduced ??
            MediaQuery.disableAnimationsOf(context)))
          IconButton(
            tooltip: scene.reducedMotion ? 'Enable motion' : 'Reduce motion',
            onPressed: () {
              final motion = ExplorerMotion.maybeOf(context);
              if (motion == null) {
                setState(() => scene.reducedMotion = _still = !_still);
              } else {
                motion.onChanged(!scene.reducedMotion);
              }
            },
            icon: Icon(
              scene.reducedMotion ? Icons.play_arrow : Icons.pause,
              color: ink,
            ),
          ),
        IconButton(
          tooltip: 'Reset light',
          icon: const Icon(Icons.wb_sunny_outlined, color: ink),
          onPressed: () => scene.aimLight(ExplorerScene.defaultLight),
        ),
        Expanded(
          child: Slider(
            min: -3.141593,
            max: 3.141593,
            value: scene.light,
            onChanged: scene.aimLight,
            onChangeEnd: (_) => sound.play(Cue.select),
            semanticFormatterCallback: (value) =>
                '${(value * 180 / 3.141593).round()} degrees',
          ),
        ),
        IconButton(
          tooltip: 'Close lighting',
          icon: const Icon(Icons.close, color: ink),
          onPressed: () => setState(() => _lighting = false),
        ),
      ],
    ),
  );
  String _crumb(int i) => switch (i) {
    0 => 'Package',
    1 => 'Delidded',
    3 => 'Zen 5 core',
    _ => scene.trail[i - 1].name,
  };

  Widget _breadcrumbs() => LayoutBuilder(
    builder: (context, bounds) {
      final last = scene.trail.length;
      final font = MediaQuery.textScalerOf(context).scale(14);
      var start = last;
      var width = 14 + font * .65 * _crumb(last).length;
      while (start > 0) {
        final more = font * .65 * _crumb(start - 1).length + 16;
        if (width + more + (start > 1 ? 38 : 0) > bounds.maxWidth) break;
        start--;
        width += more;
      }
      final short = start == last && bounds.maxWidth < 140;
      return Row(
        children: [
          if (start > 0)
            SizedBox(
              width: 38,
              child: PopupMenuButton<int>(
                tooltip: 'Earlier levels',
                onSelected: scene.goTo,
                itemBuilder: (_) => [
                  for (int i = 0; i < start; i++)
                    PopupMenuItem(value: i, child: Text(_crumb(i))),
                ],
                padding: EdgeInsets.zero,

                style: keyStyle(inset: 2, minimum: const Size(34, 40)),
                icon: const Icon(Icons.more_horiz, size: 19),
              ),
            ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  for (int i = start; i <= last; i++) ...[
                    if (i > start)
                      const Icon(Icons.chevron_right, size: 16, color: ink),
                    InkWell(
                      enableFeedback: false,
                      borderRadius: corners,
                      onTap: () => scene.goTo(i),
                      child: Container(
                        decoration: i == last ? surface(butter) : null,
                        padding: EdgeInsets.symmetric(
                          horizontal: i == last ? 7 : 0,
                          vertical: 5,
                        ),
                        child: Text(
                          short
                              ? switch (scene.level) {
                                  Level.core => 'Core',
                                  Level.dies => 'Dies',
                                  Level.io => 'I/O',
                                  _ => _crumb(i),
                                }
                              : _crumb(i),
                          semanticsLabel: _crumb(i),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: ink,
                            decoration: i == last
                                ? null
                                : TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _choosePart() async {
    final choice = await _openSheet<PartChoice>(
      PartSheet(
        title: scene.expanded ? 'Exploded view' : _crumb(scene.trail.length),
        parts: scene.parts,
        selected: scene.selected,
        unit: scene.unit,
      ),
    );
    if (mounted && choice != null) {
      scene.select(choice.part, index: choice.unit);
    }
  }

  bool get _compactFlow =>
      MediaQuery.sizeOf(context).height < 650 ||
      MediaQuery.textScalerOf(context).scale(14) > 18;

  bool get _compactLayers {
    if (_short) return true;
    if (MediaQuery.textScalerOf(context).scale(14) > 18) return true;
    if (!widget.refined) return false;
    final width = MediaQuery.sizeOf(context).width;
    return (_inside && width < 410) || (scene.expanded && width < 360);
  }

  Widget _sections() => LayoutBuilder(
    builder: (_, bounds) {
      final wide = bounds.maxWidth >= 350 || !widget.refined;
      Widget link(
        String label,
        IconData icon,
        int width,
        Color fill,
        VoidCallback open,
      ) => Expanded(
        flex: width,
        child: TextButton(
          style: keyStyle(fill: fill, inset: 5, fontSize: 13),
          onPressed: open,
          child: KeyLabel(label, icon: wide ? icon : null),
        ),
      );
      return Row(
        children: [
          link(
            'Learn',
            Icons.school_outlined,
            9,
            lavender,
            () => _open(
              LessonScreen(
                session: learning.lessons,
                challenges: widget.refined ? learning.challenges : null,
                learning: widget.refined ? learning : null,
              ),
            ),
          ),
          if (widget.refined)
            link(
              'SMT',
              Icons.call_split_rounded,
              7,
              sky,
              () => _open(const SmtScreen()),
            ),
          link(
            'Workloads',
            Icons.stacked_bar_chart,
            13,
            sky,
            () => _open(
              WorkloadScreen(
                openSite: widget.refined ? _inspection : null,
                program: widget.refined ? program : null,
              ),
            ),
          ),
          link(
            'Specs',
            Icons.list_alt_rounded,
            9,
            panel,
            () => _openSheet<void>(const SpecsSheet()),
          ),
        ],
      );
    },
  );

  bool get _short =>
      MediaQuery.sizeOf(context).height -
          MediaQuery.paddingOf(context).vertical <
      600;
  Widget _lightButton() => IconButton(
    tooltip: 'Studio lighting',
    style: keyStyle(fill: sky, minimum: const Size.square(40), inset: 5),
    icon: const Icon(Icons.wb_sunny_outlined),
    onPressed: () => setState(() => _lighting = true),
  );

  Widget _soundButton() =>
      SoundButton(() => _openSheet<void>(const SoundSheet()));

  Widget _header() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_lighting && scene.flow == null)
          _lightControls()
        else if (widget.site case final site?)
          Row(
            children: [
              Flexible(
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Activity map'),
                  ),
                ),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'From CCD ${site.ccd + 1} · Core ${site.core! + 1}',
                    style: const TextStyle(color: ink),
                  ),
                ),
              ),
            ],
          )
        else
          _sections(),
        if (!_short)
          Row(
            children: [
              const PackageMark(size: 28),
              const SizedBox(width: 9),
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    processor,
                    style: TextStyle(
                      color: ink,
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                    ),
                  ),
                ),
              ),
              _soundButton(),
              if (widget.refined && scene.flow == null && !_lighting)
                _lightButton()
              else
                const SizedBox(height: 44),
            ],
          ),
        SizedBox(
          height: 42,
          child: Row(
            children: [
              if (_inside || scene.expanded)
                IconButton(
                  tooltip: 'Back',
                  onPressed: _return,
                  icon: const Icon(Icons.arrow_back, size: 18),
                ),
              if (scene.flow != null && _compactFlow) ...[
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      stages[scene.flow!.step].$1,
                      style: const TextStyle(
                        fontSize: 18,
                        color: ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Details',
                  icon: const Icon(Icons.info_outline),
                  onPressed: _inspect,
                ),
              ] else if (scene.flow != null)
                const Expanded(
                  child: Text(
                    'Cache miss',
                    style: TextStyle(color: ink, fontWeight: FontWeight.bold),
                  ),
                )
              else if (_short && !_inside && !scene.expanded)
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, space) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        space.maxWidth < 124 ? 'Ryzen 9\n9900X' : processor,
                        semanticsLabel: processor,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -.6,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Expanded(child: _breadcrumbs()),
              if (_short && !_inside && !scene.expanded) _soundButton(),
              if (_short && widget.refined && scene.flow == null && !_lighting)
                _lightButton(),
              if (widget.refined && scene.flow == null && scene.trace == null)
                IconButton(
                  tooltip: 'Choose a part',
                  onPressed: _choosePart,
                  icon: const Icon(
                    Icons.format_list_bulleted_rounded,
                    color: ink,
                  ),
                ),
              if (scene.flow == null && scene.trace == null && _compactLayers)
                IconButton(
                  tooltip: scene.expanded ? 'Assemble' : 'Layers',
                  onPressed: scene.toggleLayers,
                  icon: Icon(
                    scene.expanded
                        ? Icons.layers_clear_outlined
                        : Icons.layers_outlined,
                  ),
                )
              else if (scene.flow == null && scene.trace == null)
                TextButton.icon(
                  onPressed: scene.toggleLayers,
                  icon: Icon(
                    scene.expanded
                        ? Icons.layers_clear_outlined
                        : Icons.layers_outlined,
                    size: 17,
                  ),
                  label: Text(scene.expanded ? 'Assemble' : 'Layers'),
                ),
              IconButton(
                tooltip: 'Reset View',
                onPressed: scene.reset,
                icon: const Icon(Icons.restart_alt, color: ink),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _open(Widget screen) async {
    if (scene.flow?.playing ?? false) scene.togglePlay();
    scene.pauseEngine();
    try {
      await Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: (_) => screen));
    } finally {
      if (mounted) scene.resumeEngine();
    }
  }

  Widget _modes() {
    Widget mode(
      String label,
      IconData icon,
      int flex,
      VoidCallback action, {
      bool selected = false,
      Color fill = panel,
    }) => Expanded(
      flex: flex,
      child: Semantics(
        selected: selected,
        child: TextButton(
          style: keyStyle(
            inset: 5,
            selected: selected,
            fill: fill,
            minimum: const Size(0, 46),
          ),
          onPressed: action,
          child: KeyLabel(label, icon: icon),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(
        children: [
          mode(
            '3D view',
            Icons.view_in_ar_outlined,
            10,
            () => scene.showFlow(false),
            selected: scene.flow == null,
          ),
          mode('How It Works', Icons.route_outlined, 14, () {
            if (_lighting) setState(() => _lighting = false);
            scene.showFlow(true);
          }, selected: scene.flow != null),
          mode(
            'Simulate',
            Icons.play_circle_outline,
            11,
            () => _open(const SimulationScreen()),
            fill: lavender,
          ),
        ],
      ),
    );
  }

  Future<T?> _openSheet<T>(Widget sheet) async {
    scene.pauseEngine();
    try {
      return await showModalBottomSheet<T>(
        context: context,
        backgroundColor: panel,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => sheet,
      );
    } finally {
      if (mounted) scene.resumeEngine();
    }
  }

  void _inspect() {
    final flow = scene.flow!;
    if (flow.playing) scene.togglePlay();
    _openSheet<void>(
      ProcessSheet(initialStep: flow.step, onStep: scene.selectStep),
    );
  }

  Widget _playback() {
    final flow = scene.flow!;
    final stage = stages[flow.step];
    final compact = _compactFlow;
    return Container(
      margin: const EdgeInsets.fromLTRB(13, 6, 16, 8),
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      decoration: surface(panel, true),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: SingleChildScrollView(
              key: ValueKey(flow.step),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            stage.$1,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: ink,
                            ),
                          ),
                        ),
                        TextButton(
                          style: keyStyle(fill: sky, inset: 6),
                          onPressed: _inspect,
                          child: const Text('Details'),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${flow.step + 1} / ${stages.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  Text(
                    stage.$2,
                    style: const TextStyle(
                      fontFamily: mono,
                      fontSize: 14,
                      height: 1.35,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                FilledButton.icon(
                  style: keyStyle(fill: flow.playing ? mint : panel),
                  onPressed: scene.togglePlay,
                  icon: Icon(flow.playing ? Icons.pause : Icons.play_arrow),
                  label: Text(flow.playing ? 'Pause' : 'Play'),
                ),
                TextButton.icon(
                  onPressed: scene.nextStep,
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Step'),
                ),
                TextButton(
                  onPressed: scene.changeSpeed,
                  child: Text(
                    '${flow.speed == .5 ? '0.5' : flow.speed.toInt()}×',
                  ),
                ),
                if (compact)
                  Text(
                    '${flow.step + 1}/${stages.length}',
                    semanticsLabel:
                        'Stage ${flow.step + 1} of ${stages.length}',
                    style: const TextStyle(color: ink, fontSize: 13),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tracePanel() {
    final trace = scene.trace!;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      decoration: surface(panel, true),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                TextButton(
                  onPressed: () => scene.startTrace(load: !trace.load),
                  child: Text(trace.load ? 'Try ADD' : 'Try LD'),
                ),
                TextButton(
                  onPressed: () => _open(
                    InstructionScreen(
                      program: program.code,
                      onProgram: program.replace,
                    ),
                  ),
                  child: const Text('Lab'),
                ),
                IconButton(
                  tooltip: 'Previous step',
                  onPressed: trace.index == 0
                      ? null
                      : () => scene.seekTrace(trace.index - 1),
                  icon: const Icon(Icons.skip_previous),
                ),
                IconButton.filled(
                  style: keyStyle(fill: trace.playing ? mint : panel, inset: 5),
                  tooltip: trace.last
                      ? 'Replay trace'
                      : trace.playing
                      ? 'Pause trace'
                      : 'Play trace',
                  onPressed: scene.playTrace,
                  icon: Icon(
                    trace.last
                        ? Icons.replay
                        : trace.playing
                        ? Icons.pause
                        : Icons.play_arrow,
                  ),
                ),
                IconButton(
                  tooltip: 'Next step',
                  onPressed: trace.last
                      ? null
                      : () => scene.seekTrace(trace.index + 1),
                  icon: const Icon(Icons.skip_next),
                ),
                IconButton(
                  tooltip: 'Close trace',
                  onPressed: scene.back,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          MetricBar(
            scale: trace.scale,
            value: (trace.index + 1) / trace.steps.length,
            height: 6,
            label: 'Step ${trace.index + 1} of ${trace.steps.length}',
          ),
          const SizedBox(height: 5),
          Text(
            '${trace.index + 1}/${trace.steps.length}  ${trace.current.title}  ·  ${trace.op.code}',
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.bold,
              backgroundColor: trace.current.cacheHit == null
                  ? null
                  : trace.current.marker,
            ),
          ),
          Text(
            trace.current.detail,
            style: const TextStyle(fontFamily: mono, color: ink),
          ),
          const Text(
            'Illustrative steps. Tap a highlighted block to pause.',
            style: TextStyle(color: ink, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _partButton(Part item, {bool simple = false}) {
    final selected = scene.selected == item;
    return Semantics(
      selected: selected,
      child: TextButton(
        style: keyStyle(
          raised: false,
          selected: selected,
          fontSize: 13,
          minimum: const Size(0, 40),
          inset: simple ? 4 : 7,
        ),
        onPressed: () => scene.select(item),
        child: KeyLabel(
          item.name,
          icon: simple
              ? null
              : selected
              ? Icons.check
              : item.color == gray
              ? Icons.block
              : item.inside != null
              ? Icons.layers_outlined
              : Icons.memory,
        ),
      ),
    );
  }

  bool get _compactPackageDetails =>
      _short &&
      scene.level == Level.package &&
      scene.selected != null &&
      scene.flow == null &&
      scene.trace == null;

  double get _panelLimit {
    final limit = MediaQuery.sizeOf(context).height * .30;
    // Allow three description lines plus the full row of part buttons.
    return _compactPackageDetails && limit < 160 ? 160 : limit;
  }

  Widget _details() {
    if (scene.trace != null) return _tracePanel();
    final part = scene.selected;
    final compact = _compactPackageDetails;
    final title = switch (scene.level) {
      Level.package => 'Package',
      Level.dies => 'Delidded',
      Level.ccd => scene.trail.last.name,
      Level.io => 'I/O die',
      Level.core => 'Zen 5 core',
    };
    final hint = scene.expanded && scene.level != Level.package
        ? 'From top to bottom, metal routing, silicon blocks and their base. Tap a block to inspect it.'
        : switch (scene.level) {
            Level.package =>
              scene.expanded
                  ? 'Lid, silicon and substrate. Drag to orbit or tap a die to inspect it.'
                  : _short
                  ? 'Drag, pinch or tap'
                  : 'Drag to orbit, pinch or scroll to zoom, or pan with two fingers. Tap the lid to look inside.',
            Level.dies =>
              'Choose a compute die or the I/O die to explore its layout.',
            Level.ccd =>
              'Six core sites are enabled. The other two are disabled.',
            Level.io =>
              'Select a block to learn how the processor communicates.',
            Level.core => 'Inspect the front end, execution units and caches.',
          };
    final large = MediaQuery.textScalerOf(context).scale(14) > 18;
    final heading = Text(
      scene.focusTitle ?? (scene.expanded ? 'Exploded view' : title),
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    );
    Widget headingRow(List<Widget> actions) => large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: actions,
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _short
                    ? FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: heading,
                      )
                    : heading,
              ),
              ...actions,
            ],
          );
    return Container(
      margin: compact
          ? const EdgeInsets.fromLTRB(13, 3, 16, 7)
          : const EdgeInsets.fromLTRB(13, 6, 16, 10),
      padding: _short
          ? const EdgeInsets.fromLTRB(8, 1, 8, 3)
          : const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: surface(panel, true),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headingRow([
            if (widget.refined &&
                part == null &&
                widget.site == null &&
                scene.level == Level.package)
              TextButton(
                style: keyStyle(fill: sky, inset: 7),
                onPressed: () =>
                    _open(WorkloadScreen(live: true, openSite: _inspection)),
                child: const KeyLabel('Live', icon: Icons.sensors),
              ),
            if (widget.refined &&
                part == null &&
                !scene.expanded &&
                scene.level != Level.io)
              TextButton.icon(
                style: keyStyle(fill: lavender, inset: 7),
                onPressed: () => scene.startTrace(),
                icon: const Icon(Icons.route_outlined, size: 18),
                label: const Text('Trace'),
              ),
            if (part?.inside != null)
              FilledButton(
                onPressed: scene.enter,
                child: Text(scene.level == Level.package ? 'Delid' : 'Explore'),
              ),
            if (part != null)
              IconButton(
                tooltip: 'Close',
                onPressed: scene.back,
                icon: const Icon(Icons.close, size: 18),
              ),
          ]),
          Text(
            part?.description ?? hint,
            style: TextStyle(
              fontFamily: mono,
              color: ink,
              fontSize: compact ? 13 : 14,
              height: compact ? 1.23 : 1.4,
            ),
          ),
          SizedBox(height: _short ? 2 : 6),
          SizedBox(
            height: 42,
            child:
                scene.level == Level.package &&
                    !scene.expanded &&
                    !large &&
                    scene.parts.length == 3
                ? Row(
                    children: [
                      for (final part in scene.parts)
                        Expanded(
                          flex: part.name.length + 3,
                          child: _partButton(part, simple: true),
                        ),
                    ],
                  )
                : ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: ListView.separated(
                      key: ValueKey((scene.level, scene.expanded)),
                      scrollDirection: Axis.horizontal,
                      itemCount: scene.parts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, index) =>
                          _partButton(scene.parts[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(disableAnimations: scene.reducedMotion),
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ValueListenableBuilder<int>(
              valueListenable: scene.changed,
              builder: (_, _, _) => PopScope<void>(
                canPop: !_lighting && !_inside && !scene.expanded,
                onPopInvokedWithResult: (didPop, result) {
                  if (!didPop) _return();
                },
                child: Column(
                  children: [
                    SizedBox(height: _short ? 3 : 8),
                    _header(),
                    Expanded(
                      child: OrbitViewport(
                        game: scene,
                        label: scene.flow != null
                            ? 'Cache miss animation'
                            : scene.trace != null
                            ? 'Core trace, ${scene.trace!.current.title}'
                            : '3D view, ${scene.focusTitle ?? _crumb(scene.trail.length)}',
                        onReset: scene.reset,
                        onMove: scene.move,
                        onTap: scene.tap,
                        onTouch: (delta) => scene.touches += delta,
                      ),
                    ),
                    FittedBox(
                      child: Text(
                        scene.flow == null
                            ? 'simplified schematic, not to scale'
                            : 'Simplified cache-miss path • not to scale',
                        style: const TextStyle(fontSize: 12, color: ink),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        // Keep the core projection still as trace captions wrap.
                        minHeight: scene.trace == null
                            ? 0
                            : MediaQuery.sizeOf(context).height * .30,
                        maxHeight: _panelLimit,
                      ),
                      child: scene.flow == null
                          ? SingleChildScrollView(child: _details())
                          : _playback(),
                    ),
                    _modes(),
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
