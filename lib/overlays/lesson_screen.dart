import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../explorer/glossary.dart';
import '../explorer/learning.dart';
import 'tour_screen.dart';
import '../explorer/challenges.dart';
import 'challenge_screen.dart';
import '../explorer/lessons.dart';
import 'simulation_screen.dart';
import 'pause_on_leave.dart';
import 'cpu_theme.dart';
import '../audio/sound.dart';

const _body = TextStyle(
  fontFamily: mono,
  fontSize: 16,
  height: 1.4,
  color: ink,
);
const _title = TextStyle(fontWeight: FontWeight.bold, fontSize: 22, color: ink);

class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.session,
    this.challenges,
    this.learning,
  });
  final Learning? learning;
  final LessonSession session;
  final ChallengeSession? challenges;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with PauseOnLeave<LessonScreen> {
  LessonSession get session => widget.session;
  Lesson get lesson => session.current;
  late int step = session.choice == null ? lesson.before : lesson.reveal;
  Timer? replay;
  bool summary = false;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    widget.learning?.storage.addListener(_saved);
  }

  void _saved() {
    if (widget.learning?.storage.value == SaveState.writeFailed) {
      sound.play(Cue.error);
    }
  }

  @override
  void didUpdateWidget(LessonScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.learning != oldWidget.learning) {
      oldWidget.learning?.storage.removeListener(_saved);
      widget.learning?.storage.addListener(_saved);
    }
  }

  @override
  void pausePlayback() {
    if (replay != null) _toggleReplay();
  }

  @override
  void dispose() {
    widget.learning?.storage.removeListener(_saved);
    replay?.cancel();
    super.dispose();
  }

  void _stop() {
    replay?.cancel();
    replay = null;
    paused = false;
  }

  void _seek(int index) => setState(() {
    if (step != index) sound.play(Cue.select);
    _stop();
    step = index;
  });

  void _toggleReplay() {
    if (replay != null) {
      setState(() {
        _stop();
        paused = true;
      });
      return;
    }
    setState(() {
      if (!paused) step = 0;
      paused = false;
      replay = Timer.periodic(const Duration(milliseconds: 1400), (_) {
        setState(() {
          step++;
          sound.play(Cue.select, automatic: true);
          if (step == lesson.frames.length - 1) _stop();
        });
      });
    });
  }

  void _open(Widget screen) async {
    if (replay != null) _toggleReplay();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  void _select(int index) => setState(() {
    _stop();
    summary = false;
    session.index = index;
    step = session.choice == null ? lesson.before : lesson.reveal;
    widget.learning?.save();
  });

  Widget _progress() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        for (final (i, item) in session.lessons.indexed)
          Expanded(
            child: Tooltip(
              message: item.title,
              child: Semantics(
                selected: i == session.index,
                child: TextButton(
                  style: keyStyle(
                    inset: 5,
                    selected: i == session.index,
                    fontSize: 16,
                    fill: !session.answers.containsKey(i)
                        ? panel
                        : session.answers[i] == item.answer
                        ? mint
                        : pink,
                  ),
                  onPressed: () => _select(i),
                  child: KeyLabel(
                    '0${i + 1}',
                    icon: !session.answers.containsKey(i)
                        ? null
                        : session.answers[i] == item.answer
                        ? Icons.check
                        : Icons.refresh,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _trace(bool revealed) {
    final frame = lesson.frames[step];
    final cycle = frame.cycle;
    return Container(
      margin: const EdgeInsets.only(right: 4, bottom: 3),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: surface(sky, true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.memory_rounded, color: ink, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  frame.heading,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (revealed)
                Text(
                  '${step + 1}/${lesson.frames.length}',
                  style: const TextStyle(color: ink),
                ),
            ],
          ),
          const Divider(height: 22, color: ink),
          for (final (label, value) in frame.rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(label, style: const TextStyle(color: ink)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (revealed) ...[
            const Divider(height: 14, color: ink),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    tooltip: 'Previous snapshot',
                    onPressed: step > 0 ? () => _seek(step - 1) : null,
                    icon: const Icon(Icons.skip_previous),
                  ),
                ),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextButton(
                      style: keyStyle(
                        fill: replay != null ? mint : panel,
                        inset: 5,
                      ),
                      onPressed: _toggleReplay,
                      child: KeyLabel(
                        replay != null
                            ? 'Pause'
                            : paused
                            ? 'Resume'
                            : 'Replay',
                        icon: replay != null
                            ? Icons.pause
                            : paused
                            ? Icons.play_arrow
                            : Icons.replay,
                      ),
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    tooltip: 'Next snapshot',
                    onPressed: step + 1 < lesson.frames.length
                        ? () => _seek(step + 1)
                        : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                ),
              ],
            ),
            if (cycle != null)
              TextButton(
                style: keyStyle(fill: lavender, minimum: const Size(48, 48)),
                onPressed: () => _open(SimulationScreen(initialCycle: cycle)),
                child: const KeyLabel('Simulate', icon: Icons.open_in_new),
              ),
            const SizedBox(height: 6),
            Text(frame.note, style: _body.copyWith(color: ink, fontSize: 14)),
          ],
        ],
      ),
    );
  }

  Widget _quiz() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(lesson.setup, style: _body),
      const SizedBox(height: 18),
      _trace(false),
      const SizedBox(height: 24),
      const Text(
        'YOUR PREDICTION',
        style: TextStyle(
          color: ink,
          letterSpacing: 1.4,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 6),
      Text(lesson.question, style: _title.copyWith(fontSize: 17)),
      const SizedBox(height: 10),
      for (final (i, choice) in lesson.choices.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: OutlinedButton(
            style: keyStyle(
              fill: panel,
              minimum: const Size(0, 56),
              inset: 12,
              fontSize: 15,
            ),
            onPressed: () => setState(() {
              session.answers[session.index] = choice;
              sound.play(choice == lesson.answer ? Cue.correct : Cue.retry);
              widget.learning?.save();
              step = lesson.reveal;
            }),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: surface(lavender),
                  child: Text(String.fromCharCode(65 + i)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(choice)),
                const Icon(Icons.chevron_right, color: ink),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _feedback(String choice) {
    final correct = choice == lesson.answer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lesson.question, style: _body),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Container(
            decoration: surface(correct ? mint : pink, true),
            margin: const EdgeInsets.only(right: 4, bottom: 4),
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Icon(
                  correct ? Icons.check_circle_outline : Icons.cancel_outlined,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    correct
                        ? 'Correct · $choice'
                        : 'You chose $choice. The answer is ${lesson.answer}.',
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final advanced in [false, true])
              ChoiceChip(
                label: Text(advanced ? 'Advanced' : 'Beginner'),
                selected: session.advanced == advanced,
                onSelected: (_) {
                  setState(() => session.advanced = advanced);
                  widget.learning?.save();
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          session.advanced ? lesson.advanced : lesson.beginner,
          style: _body,
        ),
        const SizedBox(height: 16),
        _trace(true),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () {
                session.answers.remove(session.index);
                _select(session.index);
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
            FilledButton(
              onPressed: () {
                if (session.complete) {
                  sound.play(Cue.complete);
                  setState(() {
                    _stop();
                    summary = true;
                  });
                } else {
                  session.advance();
                  _select(session.index);
                }
              },
              child: Text(session.complete ? 'See results' : 'Next lesson'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _restart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: panel,
        shape: const RoundedRectangleBorder(
          borderRadius: corners,
          side: outline,
        ),
        insetPadding: const EdgeInsets.all(18),
        child: ReadoutScroll(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 14, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Restart lessons?', style: _title),
                const SizedBox(height: 12),
                Text(
                  widget.learning == null
                      ? 'This clears your lesson answers and returns to the first lesson.'
                      : 'This clears your lesson answers. You keep your badges, tour progress and challenge results.',
                  style: _body,
                ),
                const SizedBox(height: 16),
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Keep answers'),
                ),
                TextButton(
                  style: keyStyle(fill: pink),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Clear answers'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    session.answers.clear();
    _select(0);
  }

  Widget _results() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${session.correct} of ${session.lessons.length} correct',
        style: _title,
      ),
      const SizedBox(height: 8),
      const Text(
        'Choose a lesson to review the trace or retry your prediction.',
        style: _body,
      ),
      const SizedBox(height: 18),
      for (final (i, item) in session.lessons.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: TextButton(
            style: keyStyle(
              fill: session.answers[i] == item.answer ? mint : pink,
            ),
            onPressed: () => _select(i),
            child: Row(
              children: [
                Icon(
                  session.answers[i] == item.answer
                      ? Icons.check_circle_outline
                      : Icons.refresh,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title),
                        Text(
                          'Your answer · ${session.answers[i]}',
                          style: copyStyle,
                        ),
                      ],
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      const SizedBox(height: 18),
      FilledButton(onPressed: _restart, child: const Text('Start again')),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: panel,
    appBar: AppBar(
      backgroundColor: panel,
      foregroundColor: ink,
      titleSpacing: 0,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('CPU lessons', style: _title.copyWith(fontSize: 19)),
      ),
      actions: [
        if (MediaQuery.textScalerOf(context).scale(14) > 18)
          IconButton(
            tooltip: 'Glossary',
            onPressed: () => _open(const _Glossary()),
            icon: const Icon(Icons.menu_book_outlined),
          )
        else
          TextButton.icon(
            onPressed: () => _open(const _Glossary()),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Glossary'),
          ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                if (!summary) _progress(),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey((session.index, session.choice, summary)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.learning case final book?) ...[
                          FilledButton.icon(
                            style: keyStyle(
                              fill: lavender,
                              minimum: const Size(0, 52),
                              fontSize: 15,
                            ),
                            onPressed: () => _open(TourScreen(book)),
                            icon: const Icon(Icons.route_outlined),
                            label: Text(
                              book.checkpoint > 0
                                  ? 'Resume guided tour'
                                  : book.toured
                                  ? 'Replay guided tour'
                                  : 'Guided tour',
                            ),
                          ),
                          if (book.badges.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: StatusTag(
                                'Badges · ${book.badges.join(" · ")}',
                                icon: Icons.verified_outlined,
                                fill: mint,
                              ),
                            ),
                          ValueListenableBuilder<SaveState>(
                            valueListenable: book.storage,
                            builder: (context, state, _) => switch (state) {
                              SaveState.ready ||
                              SaveState.saving => const SizedBox.shrink(),
                              SaveState.writeFailed => Semantics(
                                liveRegion: true,
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const StatusTag(
                                      'Changes are only in this session.',
                                      icon: Icons.error_outline,
                                      fill: pink,
                                    ),
                                    TextButton.icon(
                                      onPressed: book.save,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry saving'),
                                    ),
                                  ],
                                ),
                              ),
                              SaveState.unavailable => const StatusTag(
                                'Local storage is unavailable. Progress stays in this session. Reopen the app to try again.',
                                icon: Icons.error_outline,
                                fill: pink,
                              ),
                              SaveState.unreadable => const StatusTag(
                                'Saved progress could not be read. The original record is untouched. New changes stay in this session.',
                                icon: Icons.error_outline,
                                fill: pink,
                              ),
                            },
                          ),
                        ],
                        if (widget.challenges case final challenges?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: OutlinedButton.icon(
                              style: keyStyle(
                                fill: sky,
                                minimum: const Size(0, 52),
                                fontSize: 15,
                              ),
                              icon: const Icon(Icons.emoji_events_outlined),
                              label: const Text('Optimization challenges'),
                              onPressed: () => _open(
                                ChallengeScreen(
                                  session: challenges,
                                  onChanged: widget.learning?.save,
                                ),
                              ),
                            ),
                          ),
                        if (summary)
                          _results()
                        else ...[
                          Text(lesson.title, style: _title),
                          const SizedBox(height: 10),
                          if (session.choice case final choice?)
                            _feedback(choice)
                          else
                            _quiz(),
                        ],
                        const SizedBox(height: 20),
                        const Text(
                          'Illustrative model · No hardware measurements',
                          textAlign: TextAlign.center,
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
    ),
  );
}

class _Glossary extends StatefulWidget {
  const _Glossary();

  @override
  State<_Glossary> createState() => _GlossaryState();
}

class _GlossaryState extends State<_Glossary> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = searchGlossary(search.text).toList();
    return Scaffold(
      backgroundColor: panel,
      appBar: AppBar(
        backgroundColor: panel,
        title: const Text('Glossary', style: _title),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search CPU terms',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(search.clear),
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                if (entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 22),
                    child: Text(
                      'No matches. Try a shorter term or an abbreviation.',
                      style: _body,
                    ),
                  ),
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          entry.key,
                          style: _title.copyWith(fontSize: 16, color: ink),
                        ),
                        const SizedBox(height: 4),
                        Text(entry.value, style: copyStyle),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
