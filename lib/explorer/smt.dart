/// Two short streams, each with at most one request per teaching step.
/// Slots represent resource classes, not Zen 5 widths or measured timings.
enum Slot {
  integer('I', 'integer'),
  memory('M', 'memory'),
  vector('V', 'vector');

  const Slot(this.code, this.label);
  final String code, label;
}

enum Placement {
  serial('In sequence', 'Run A first, then B on the same core.'),
  smt('SMT', 'Two threads share one core. The winner alternates on conflicts.'),
  separate('Two cores', 'Give each thread its own set of slots.');

  const Placement(this.label, this.detail);
  final String label, detail;
}

enum Pairing {
  mixed('Mixed', [
    Slot.integer,
    Slot.integer,
    Slot.memory,
    Slot.vector,
    Slot.integer,
    Slot.memory,
  ]),
  competing('Competing', [
    Slot.integer,
    Slot.integer,
    Slot.integer,
    Slot.integer,
    Slot.integer,
    Slot.integer,
  ]),
  complementary('Complementary', [
    Slot.memory,
    Slot.vector,
    Slot.memory,
    Slot.vector,
    Slot.vector,
    Slot.memory,
  ]);

  const Pairing(this.label, this.second);
  final String label;
  final List<Slot> second;
}

class Issue {
  const Issue(this.request, this.waiting);
  final Slot? request;
  final bool waiting;
  bool get issued => request != null && !waiting;
  String get label => request == null
      ? 'Idle'
      : '${waiting ? "Wait for" : "Use"} ${request!.label}';
}

typedef ThreadStep = ({Issue a, Issue b});

class ThreadRun {
  ThreadRun(this.pairing, this.placement)
    : steps = schedule(
        List.filled(work, Slot.integer),
        pairing.second,
        placement,
      );

  static List<ThreadStep> schedule(
    List<Slot> a,
    List<Slot> b,
    Placement placement,
  ) {
    var nextA = 0, nextB = 0;
    var priorityA = true;
    final log = <ThreadStep>[];
    while (nextA < a.length || nextB < b.length) {
      final ra = nextA < a.length ? a[nextA] : null;
      final rb =
          nextB == b.length || (placement == Placement.serial && ra != null)
          ? null
          : b[nextB];
      final conflict = placement == Placement.smt && ra != null && ra == rb;
      final row = (
        a: Issue(ra, conflict && !priorityA),
        b: Issue(rb, conflict && priorityA),
      );
      if (row.a.issued) nextA++;
      if (row.b.issued) nextB++;
      if (conflict) priorityA = !priorityA;
      log.add(row);
    }
    return List.unmodifiable(log);
  }

  static const work = 6;
  final Pairing pairing;
  final Placement placement;
  final List<ThreadStep> steps;
  int get waits =>
      steps.where((step) => step.a.waiting || step.b.waiting).length;
  int get overlap =>
      steps.where((step) => step.a.issued && step.b.issued).length;
}
