import 'dart:convert';

import 'challenges.dart';
import 'lessons.dart';
import 'learning_device.dart' if (dart.library.js_interop) 'learning_web.dart';

class Learning {
  final lessons = LessonSession();
  final challenges = ChallengeSession();
  int checkpoint = 0;
  bool toured = false, perfect = false, offlineSave = true;
  List<String> get badges => [
    if (toured) 'Explorer',
    if (perfect) 'Analyst',
    if (challenges.solved == challenges.challenges.length) 'Optimizer',
  ];

  String encode() => jsonEncode({
    'checkpoint': checkpoint,
    'toured': toured,
    'perfect': perfect,
    'answers': [
      for (int i = 0; i < lessons.lessons.length; i++) lessons.answers[i],
    ],
    'best': [for (final game in challenges.challenges) game.best],
  });

  static Learning decode(String? json) {
    final book = Learning();
    if (json == null) return book;
    try {
      final map = jsonDecode(json) as Map;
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
        if (book.lessons.choice != null) book.lessons.advance();
      }
      if (map['best'] case final List best) {
        for (final (i, game) in book.challenges.challenges.indexed) {
          if (i < best.length &&
              best[i] is int &&
              (best[i] as int) >= game.puzzle.target) {
            game.best = best[i] as int;
          }
        }
      }
      return book;
    } catch (_) {
      return Learning();
    }
  }

  static Future<Learning> read() async {
    try {
      return decode(await readLearning());
    } catch (_) {
      return Learning()..offlineSave = false;
    }
  }

  Future<void> save() async {
    perfect = perfect || lessons.correct == lessons.lessons.length;
    try {
      await writeLearning(encode());
      offlineSave = true;
    } catch (_) {
      offlineSave = false;
    }
  }
}
