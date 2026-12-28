import 'cache_experiment.dart';
import 'simulation.dart';

/// A short excerpt of the simulator or Cache lab. The question starts on
/// [before] and answering jumps to [reveal]. Both are local frame indices.
class Lesson {
  const Lesson({
    required this.title,
    required this.setup,
    required this.question,
    required this.choices,
    required this.answer,
    required this.beginner,
    required this.advanced,
    required this.frames,
    required this.before,
    required this.reveal,
  });

  final String title, setup, question, answer, beginner, advanced;
  final List<String> choices;
  final List<LessonFrame> frames;
  final int before, reveal;
}

typedef LessonFrame = ({
  int? cycle,
  String heading,
  List<(String, String)> rows,
  String note,
});

/// Keep progress across visits to Learn for the lifetime of the explorer.
class LessonSession {
  final lessons = buildLessons();
  final answers = <int, String>{};
  int index = 0;
  bool advanced = false;

  Lesson get current => lessons[index];
  String? get choice => answers[index];
  int get correct =>
      answers.entries.where((e) => lessons[e.key].answer == e.value).length;
  bool get complete => answers.length == lessons.length;

  void advance() {
    for (var offset = 1; offset <= lessons.length; offset++) {
      final next = (index + offset) % lessons.length;
      if (!answers.containsKey(next)) {
        index = next;
        return;
      }
    }
  }
}

List<Lesson> buildLessons() {
  final run = CpuSimulation();
  final cycles = run.cycles;
  final arithmetic = [Op.load, Op.add, Op.mul];
  final firstReady = cycles.indexWhere(
    (c) => arithmetic.any((op) => c.states[op.index] == StateAtCycle.ready),
  );
  final winner = arithmetic.singleWhere(
    (op) => cycles[firstReady].states[op.index] == StateAtCycle.ready,
  );
  final resolve = run.resolution;
  final branch = cycles[resolve];
  final modified = cycles.indexWhere((c) => c.first == LineState.modified);
  final owner = cycles[modified];
  final invalidate = cycles.indexWhere(
    (c) => c.transfers.any((t) => t.kind == Packet.invalidate),
  );
  final cache = traceCache(Workload.conflict.lines.take(4).toList());
  final replacement = cache.last;

  String status(Enum state, int? value) =>
      value == null ? state.name : '${state.name} · $value';

  String result(Cycle frame, Op op) =>
      status(frame.states[op.index], frame.values[op.index]);

  List<LessonFrame> excerpt(
    int start,
    int end,
    List<(String, String)> Function(Cycle) rows,
  ) => [
    for (int i = start; i <= end; i++)
      (
        cycle: i,
        heading: 'Model cycle $i',
        rows: rows(cycles[i]),
        note: cycles[i].caption,
      ),
  ];

  return [
    Lesson(
      title: 'Working out of order',
      setup: 'LD loads X from RAM into R1. ADD puts 2 + 3 in R2. MUL needs both registers to calculate R3.',
      question: 'Which instruction finishes first?',
      choices: const ['LD', 'ADD', 'MUL'],
      answer: winner.code.split(' ').first,
      beginner: 'ADD already has both numbers, so it can finish while the load waits for RAM. MUL still needs X.',
      advanced: 'ADD produces R2 before LD produces R1. The scheduler holds MUL for a true data dependency. ADD can supply its result early, but it retires in program order behind LD.',
      frames: excerpt(
        firstReady - 2,
        run.loadReady + 1,
        (c) => [for (final op in arithmetic) (op.code, result(c, op))],
      ),
      before: 1,
      reveal: 2,
    ),
    Lesson(
      title: 'Predicting a branch',
      setup:
          'The core predicts the branch will skip SUB and starts ADD. The branch takes the SUB path if R3 exceeds 30. Here R3 is X × 5 and X is ${run.input}.',
      question: 'What happens to the early ADD result in R4?',
      choices: const ['It retires', 'It waits for RAM', 'It gets flushed'],
      answer: switch (branch.states[Op.fall.index]) {
        StateAtCycle.flushed => 'It gets flushed',
        StateAtCycle.wait => 'It waits for RAM',
        _ => 'It retires',
      },
      beginner:
          'R3 is ${branch.values[Op.mul.index]}, so the core takes the SUB path. It throws away the early ADD result and starts SUB.',
      advanced: 'The branch resolves as taken. The speculative ADD cannot retire, so the core flushes its result and fetches SUB. Only the corrected value of R4 reaches the store.',
      frames: excerpt(
        resolve - 2,
        cycles.indexWhere(
          (c) => c.states[Op.taken.index] == StateAtCycle.ready,
        ),
        (c) => [
          (
            'R3 > 30',
            c.branchTaken == null
                ? 'unresolved'
                : c.branchTaken!
                ? 'taken'
                : 'not taken',
          ),
          (Op.fall.code, result(c, Op.fall)),
          (Op.taken.code, result(c, Op.taken)),
        ],
      ),
      before: 1,
      reveal: 2,
    ),
    Lesson(
      title: 'Two copies of X',
      setup:
          'Both cores hold X = ${run.input}. Core A wants to store ${owner.firstValue}. It must get permission to change the shared line first.',
      question: 'When A modifies X, what is the state of B’s copy?',
      choices: [for (final state in LineState.values) state.name],
      answer: owner.second.name,
      beginner:
          'Core B marks its old copy invalid before A writes. When B reads again, A supplies the new value even though RAM still holds ${owner.memory}.',
      advanced: 'B acknowledges the invalidation before A takes modified ownership. A forwards the updated line on B’s next request. In this model the transfer also updates RAM, leaving both caches shared.',
      frames: excerpt(
        invalidate,
        run.last,
        (c) => [
          ('Core A', status(c.first, c.firstValue)),
          ('Core B', status(c.second, c.secondValue)),
          ('RAM', 'X = ${c.memory}'),
        ],
      ),
      before: 0,
      reveal: modified - invalidate,
    ),
    Lesson(
      title: 'Making room in cache',
      setup: 'In the separate Cache lab, even lines share two slots. A full set replaces the line used least recently. Read 0, 2, then 0 again.',
      question: 'Which line leaves when line ${replacement.line} arrives?',
      choices: const ['Line 0', 'Line 2', 'Neither'],
      answer: replacement.victim == null
          ? 'Neither'
          : 'Line ${replacement.victim}',
      beginner:
          'Reading 0 again keeps it fresh. Line ${replacement.victim} went longer without a read, so line ${replacement.line} takes its place.',
      advanced: 'All four accesses map to set 0. The hit on line 0 updates recency without moving data. The next miss evicts the least recently used line, even with free slots in set 1.',
      frames: [
        for (final (i, access) in cache.indexed)
          (
            cycle: null,
            heading: 'Cache lab · Access ${i + 1}',
            rows: [
              ('Read line ${access.line}', access.hit ? 'hit' : 'miss'),
              for (int slot = 0; slot < 2; slot++)
                (
                  'Set 0 · Slot $slot',
                  access.slots[slot] == null
                      ? 'empty'
                      : 'Line ${access.slots[slot]}',
                ),
            ],
            note: access.hit
                ? 'Line ${access.line} is already here. It becomes the most recently used line.'
                : access.victim == null
                ? 'Line ${access.line} fills a free slot.'
                : 'Line ${access.line} replaces line ${access.victim}.',
          ),
      ],
      before: cache.length - 2,
      reveal: cache.length - 1,
    ),
  ];
}
