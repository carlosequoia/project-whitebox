import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'challenges.dart';
import 'lessons.dart';
import 'learning_device.dart' if (dart.library.js_interop) 'learning_web.dart';

enum SaveState { ready, saving, writeFailed, unreadable, unavailable }

class Learning {
  static const _storageTimeout = Duration(seconds: 3);
  final lessons = LessonSession();
  final challenges = ChallengeSession();
  int checkpoint = 0;
  bool toured = false, perfect = false;
  final _state = ValueNotifier(SaveState.ready);
  ValueListenable<SaveState> get storage => _state;
  bool get offlineSave =>
      _state.value == SaveState.ready || _state.value == SaveState.saving;
  Future<void>? _writing;
  String? _pending;
  List<String> get badges => [
    if (toured) 'Explorer',
    if (perfect) 'Analyst',
    if (challenges.solved == challenges.challenges.length) 'Optimizer',
  ];

  String encode() => jsonEncode({
    'version': 2,
    'checkpoint': checkpoint,
    'toured': toured,
    'perfect': perfect,
    'lesson': lessons.index,
    'advanced': lessons.advanced,
    'answers': [
      for (int i = 0; i < lessons.lessons.length; i++) lessons.answers[i],
    ],
    'best': [for (final game in challenges.challenges) game.best],
    'challenge': challenges.current.puzzle.name,
    'drafts': {
      for (final game in challenges.challenges)
        game.puzzle.name: game.snapshot(),
    },
  });

  static Learning decode(String? json) {
    final book = Learning();
    if (json == null) return book;
    // A complete progress record is under 1 KiB. Avoid parsing unrelated,
    // unexpectedly large storage on the startup isolate.
    if (json.length > 64 * 1024) {
      book._state.value = SaveState.unreadable;
      return book;
    }
    // Keep the existing storage key. The original record had no version.
    Object? map;
    try {
      map = jsonDecode(json);
    } on FormatException {
      book._state.value = SaveState.unreadable;
      return book;
    }
    if (map is! Map ||
        (map.containsKey('version') &&
            map['version'] != 1 &&
            map['version'] != 2) ||
        !_hasProgress(map)) {
      book._state.value = SaveState.unreadable;
      return book;
    }
    if (map['checkpoint'] case final int step) {
      book.checkpoint = step.clamp(0, 5);
    }
    book.toured = map['toured'] == true;
    book.perfect = map['perfect'] == true;
    if (map['answers'] case final List answers) {
      for (final (i, item) in book.lessons.lessons.indexed) {
        if (i < answers.length && item.choices.contains(answers[i])) {
          book.lessons.answers[i] = answers[i] as String;
        }
      }
    }
    book.lessons.advanced = map['advanced'] == true;
    if (map['lesson'] case final int index
        when index >= 0 && index < book.lessons.lessons.length) {
      book.lessons.index = index;
    } else if (book.lessons.choice != null) {
      book.lessons.advance();
    }
    final best = map['best'];
    final drafts = map['drafts'];
    for (final (i, game) in book.challenges.challenges.indexed) {
      final name = game.puzzle.name;
      if (map['challenge'] == name) {
        book.challenges.index = i;
      }
      game.restore(
        best is List && i < best.length ? best[i] : null,
        drafts is Map ? drafts[name] : null,
      );
    }
    return book;
  }

  // A syntactically valid object may still belong to another schema.
  // Accept partial legacy saves, but never replace an unrecognized record.
  static bool _hasProgress(Map<Object?, Object?> map) =>
      map['answers'] is List ||
      map['best'] is List ||
      map['drafts'] is Map ||
      map['checkpoint'] is int ||
      map['toured'] is bool ||
      map['perfect'] is bool ||
      map['lesson'] is int ||
      map['advanced'] is bool ||
      map['challenge'] is String;

  static Future<Learning> read() async {
    try {
      // A stalled platform handler must not block the first app screen.
      return decode(await readLearning().timeout(_storageTimeout));
    } catch (_) {
      final book = Learning();
      book._state.value = SaveState.unavailable;
      return book;
    }
  }

  Future<void> save() {
    perfect = perfect || lessons.correct == lessons.lessons.length;
    // A failed read must never cause an empty session to replace a record.
    if (_state.value == SaveState.unreadable ||
        _state.value == SaveState.unavailable) {
      return Future.value();
    }
    _pending = encode();
    return _writing ??= Future.microtask(_flush);
  }

  // Android serializes the channel on its own queue. Web storage writes
  // synchronously. A missing reply must not keep the UI saving forever.
  Future<void> _flush() async {
    _state.value = SaveState.saving;
    var result = SaveState.ready;
    while (_pending != null) {
      final snapshot = _pending!;
      _pending = null;
      try {
        await writeLearning(snapshot).timeout(_storageTimeout);
        result = SaveState.ready;
      } catch (_) {
        result = SaveState.writeFailed;
      }
    }
    _writing = null;
    _state.value = result;
  }
}
