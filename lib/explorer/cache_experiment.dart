/// A small, independent teaching cache. Line numbers describe references, not
/// real addresses, associativity or replacement policy of a specific chip.
enum Workload {
  reuse('Reuse', [0, 1, 0, 1, 2, 3, 0, 1]),
  conflict('Conflict', [0, 2, 0, 4, 2, 4, 0, 2]),
  stream('Stream', [0, 1, 2, 3, 4, 5, 6, 7]);

  const Workload(this.label, this.lines);
  final String label;
  final List<int> lines;
}

class CacheAccess {
  const CacheAccess(
    this.line,
    this.slot,
    this.hit,
    this.victim,
    this.slots,
    this.hits,
  );
  final int line, slot, hits;
  final bool hit;
  final int? victim;
  final List<int?> slots;
}

enum Replacement { lru, fifo }

/// Two sets with two ways each. Only LRU refreshes recency on a hit.
List<CacheAccess> traceCache(
  List<int> lines, {
  Replacement policy = Replacement.lru,
}) {
  final slots = List<int?>.filled(4, null);
  final oldest = [0, 2];
  final steps = <CacheAccess>[];
  int hits = 0;
  for (final line in lines) {
    final set = line % 2;
    final base = set * 2;
    final match = slots.indexOf(line);
    final hit = match >= 0;
    final slot = hit ? match : oldest[set];
    final victim = hit ? null : slots[slot];
    if (hit) hits++;
    slots[slot] = line;
    if (!hit || policy == Replacement.lru) {
      oldest[set] = slot == base ? base + 1 : base;
    }
    steps.add(
      CacheAccess(line, slot, hit, victim, List.unmodifiable(slots), hits),
    );
  }
  return List.unmodifiable(steps);
}
