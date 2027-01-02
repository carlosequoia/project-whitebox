import 'data.dart';

// Reuse descriptions from the part cards so specifications stay in data.dart.
final _entries =
    <String, String>{
        for (final part in [
          ...packageParts,
          ...ioParts,
          ...coreParts,
          ccdParts.last,
        ])
          part.name: part.description,
        'ADD': 'Add two numbers. In the first lesson, ADD can use 2 and 3 immediately.',
        'Architecture': specNotes['Architecture']!,
        'Boost clock': specNotes['Boost clock']!,
        'Branch': 'An instruction that selects where execution continues. In the simulator, BGT means branch if greater than.',
        'Cache coherence': 'Rules that keep copies of a memory location consistent across cores. The simulator invalidates old copies before a write.',
        'Cache hit': 'The requested line is already in this cache. A miss means the search must continue elsewhere.',
        'Cache miss': 'The line is absent at this level, so the request continues through the memory hierarchy.',
        'Cache line': 'A block of neighboring bytes that a cache stores and transfers together.',
        'CCD': dies.first.description,
        'Core': 'A processor unit that fetches and executes instructions.',
        'Cycle': 'One step of the simulator. Model cycles illustrate event order and do not measure hardware latency.',
        'Data dependency': 'One instruction needs a value produced by another. MUL needs both the load and ADD results.',
        'Eviction': 'Removing a cached line to make room for another line.',
        'FIFO': 'First in, first out. When a set is full, this policy evicts its oldest arrival. Reading a line again does not change that order.',
        'Flush': 'Discard work that cannot retire, such as instructions from a wrong branch prediction.',
        'Invalid': 'The core cannot use this cached copy. It must request the line again.',
        'I/O die': dies.last.description,
        'LD': 'Lesson shorthand for loading a value from memory or cache into a register.',
        'LRU': 'Least recently used. When a set is full, this policy evicts the line that went longest without an access.',
        'Modified': 'In the model, this core holds the only valid copy and RAM may have an older value.',
        'MUL':
            'Multiply two numbers. A missing input keeps the multiply waiting.',
        'Out-of-order execution': 'A core can run a later instruction while an earlier one waits, provided the inputs and execution resources are available.',
        'RAM': 'Random access memory. In these lessons it supplies data when the modeled caches miss.',
        'Register': 'A small storage location in a core. The simulator names its registers R1 through R4.',
        'Retirement': 'The core commits instructions in program order. A store can retire before its value becomes visible to another core.',
        'Set': 'A group of cache slots where a line can go. The Cache lab maps even lines to set 0 and odd lines to set 1.',
        'Shared': 'A valid, clean cache line that other cores may also hold.',
        'SMT': 'Simultaneous multithreading lets two hardware threads share one Zen 5 core and its execution resources.',
        'Speculation': 'Starting work before the core knows whether it will need the result. A wrong prediction can cause a flush.',
        'ST': 'Simulator shorthand for store. ST copies the value in R4 to the location X. The two cores must agree on which copy is current.',
        'SUB': 'Subtract the second number from the first.',
        'TDP': specNotes['TDP']!,
      }.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

Iterable<MapEntry<String, String>> searchGlossary(String query) {
  final term = query.trim().toLowerCase();
  bool exact(MapEntry<String, String> e) => e.key.toLowerCase() == term;
  bool matchesTitle(MapEntry<String, String> e) =>
      e.key.toLowerCase().contains(term);
  return _entries
      .where(exact)
      .followedBy(_entries.where((e) => !exact(e) && matchesTitle(e)))
      .followedBy(
        _entries.where(
          (e) => !matchesTitle(e) && e.value.toLowerCase().contains(term),
        ),
      );
}
