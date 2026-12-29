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

const _ink = Color(0xff122442),
    _blue = Color(0xff165be3),
    _muted = Color(0xff536682),
    _mint = Color(0xff007566),
    _panel = Color(0xfff1f6fd);
const _body = TextStyle(
  fontFamily: 'Roboto',
  fontSize: 16,
  height: 1.4,
  color: _ink,
);
const _title = TextStyle(
  fontWeight: FontWeight.bold,
  fontSize: 22,
  color: _ink,
);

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
  void pausePlayback() {
    if (replay != null) _toggleReplay();
  }

  @override
  void dispose() {
    replay?.cancel();
    super.dispose();
  }

  void _stop() {
    replay?.cancel();
    replay = null;
    paused = false;
  }

  void _seek(int index) => setState(() {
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

  Widget _progress() => Row(
    children: [
      for (final (i, item) in session.lessons.indexed)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Tooltip(
              message: item.title,
              child: TextButton(
                onPressed: () => _select(i),
                style: TextButton.styleFrom(
                  backgroundColor: i == session.index ? _blue : _panel,
                  foregroundColor: i == session.index ? Colors.white : _ink,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('0${i + 1}'),
                      if (session.answers.containsKey(i)) ...[
                        const SizedBox(width: 5),
                        Icon(
                          session.answers[i] == item.answer
                              ? Icons.check
                              : Icons.refresh,
                          size: 17,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _trace(bool revealed) {
    final frame = lesson.frames[step];
    final cycle = frame.cycle;
    const light = Color(0xff92caff);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.memory_rounded, color: light, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  frame.heading,
                  style: const TextStyle(
                    color: light,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (revealed)
                Text(
                  '${step + 1}/${lesson.frames.length}',
                  style: const TextStyle(color: light),
                ),
            ],
          ),
          const Divider(height: 22, color: Color(0xff375070)),
          for (final (label, value) in frame.rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      label,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: Color(0xff76edcf),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (revealed) ...[
            const Divider(height: 14, color: Color(0xff375070)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  IconButton(
                    color: Colors.white,
                    disabledColor: _muted,
                    tooltip: 'Previous snapshot',
                    onPressed: step > 0 ? () => _seek(step - 1) : null,
                    icon: const Icon(Icons.skip_previous),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: light),
                    onPressed: _toggleReplay,
                    icon: Icon(
                      replay != null
                          ? Icons.pause
                          : paused
                          ? Icons.play_arrow
                          : Icons.replay,
                    ),
                    label: Text(
                      replay != null
                          ? 'Pause'
                          : paused
                          ? 'Resume'
                          : 'Replay',
                    ),
                  ),
                  IconButton(
                    color: Colors.white,
                    disabledColor: _muted,
                    tooltip: 'Next snapshot',
                    onPressed: step + 1 < lesson.frames.length
                        ? () => _seek(step + 1)
                        : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                  if (cycle != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: light),
                      onPressed: () =>
                          _open(SimulationScreen(initialCycle: cycle)),
                      label: const Text('Simulate'),
                      icon: const Icon(Icons.open_in_new, size: 16),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              frame.note,
              style: _body.copyWith(color: Colors.white, fontSize: 14),
            ),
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
          color: _blue,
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
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              side: const BorderSide(color: Color(0xffccdcf4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => setState(() {
              session.answers[session.index] = choice;
              widget.learning?.save();
              step = lesson.reveal;
            }),
            child: Row(
              children: [
                Text(
                  String.fromCharCode(65 + i),
                  style: const TextStyle(color: _blue),
                ),
                const SizedBox(width: 18),
                Expanded(child: Text(choice)),
                const Icon(Icons.chevron_right, color: _muted),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _feedback(String choice) {
    final correct = choice == lesson.answer;
    final color = correct ? _mint : const Color(0xff994309);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lesson.question, style: _body),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(
                correct ? Icons.check_circle_outline : Icons.info_outline,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  correct
                      ? 'Correct · $choice'
                      : 'You chose $choice. The answer is ${lesson.answer}.',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final advanced in [false, true])
              ChoiceChip(
                label: Text(advanced ? 'Advanced' : 'Beginner'),
                selected: session.advanced == advanced,
                showCheckmark: false,
                selectedColor: _blue,
                labelStyle: TextStyle(
                  color: session.advanced == advanced ? Colors.white : _ink,
                ),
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
              style: FilledButton.styleFrom(backgroundColor: _blue),
              onPressed: () {
                if (session.complete) {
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
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: session.answers[i] == item.answer
              ? const Icon(Icons.check_circle_outline, color: _mint)
              : const Icon(Icons.refresh, color: _blue),
          title: Text(item.title),
          subtitle: Text('Your answer · ${session.answers[i]}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _select(i),
        ),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: () {
          session.answers.clear();
          _select(0);
        },
        child: const Text('Start again'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _ink,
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
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.learning case final book?) ...[
                          FilledButton.icon(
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
                            Text(
                              'Badges · ${book.badges.join(" · ")}',
                              style: const TextStyle(color: _mint),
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
                                    const Text(
                                      'Changes are only in this session.',
                                    ),
                                    TextButton.icon(
                                      onPressed: book.save,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry saving'),
                                    ),
                                  ],
                                ),
                              ),
                              SaveState.unavailable => const Text(
                                'Local storage is unavailable. Progress stays in this session. Reopen the app to try again.',
                              ),
                              SaveState.unreadable => const Text(
                                'Saved progress could not be read. The original record is untouched. New changes stay in this session.',
                              ),
                            },
                          ),
                        ],
                        if (widget.challenges case final challenges?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: OutlinedButton.icon(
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Glossary', style: _title),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search CPU terms',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: _panel,
                    border: OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.circular(14),
                    ),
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
                        Text(
                          entry.key,
                          style: _title.copyWith(fontSize: 16, color: _blue),
                        ),
                        const SizedBox(height: 4),
                        Text(entry.value, style: _body),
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
