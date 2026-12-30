import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/challenges.dart';
import 'package:game1_betabuild/explorer/learning.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cpu_explorer/learning');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'legacy records resume the next unanswered lesson and retain badges',
    () {
      final book = Learning.decode(
        jsonEncode({
          'checkpoint': 4,
          'toured': true,
          'perfect': true,
          'answers': ['ADD', 'unknown', 'invalid'],
          'best': [for (final puzzle in Puzzle.values) puzzle.target],
        }),
      );
      expect(book.lessons.index, 1);
      expect(book.lessons.correct, 2);
      expect(book.badges, ['Explorer', 'Analyst', 'Optimizer']);
      expect(book.checkpoint, 4);
      expect(book.storage.value, SaveState.ready);
      final restored = Learning.decode(book.encode());
      expect(restored.encode(), book.encode());
    },
  );

  test('resume preserves puzzle drafts, attempts and visible results without running again', () {
    final book = Learning();
    book.lessons
      ..index = 2
      ..advanced = true;
    book.lessons.answers[2] = book.lessons.current.answer;
    book.challenges.index = 1;
    final games = book.challenges.challenges;
    games.first
      ..run()
      ..tap(0)
      ..tap(3)
      ..run();
    games[1]
      ..run()
      ..tap(2)
      ..tap(3);
    games.last
      ..run()
      ..reset();
    final restored = Learning.decode(book.encode());
    expect(restored.lessons.index, 2);
    expect(restored.lessons.advanced, isTrue);
    expect(restored.lessons.choice, book.lessons.choice);
    expect(restored.challenges.index, 1);
    final resumed = restored.challenges.challenges;
    expect(resumed.first.attempts, 2);
    expect(resumed.first.solved, isTrue);
    expect(resumed.first.result!.events, games.first.result!.events);
    expect(resumed[1].tile(2), games[1].tile(2));
    expect(resumed[1].result, isNull);
    expect(resumed.last.result, isNull);
    expect(restored.encode(), book.encode());
  });

  test('invalid tile IDs cannot add, remove or duplicate work', () {
    for (final order in [
      [0, 1],
      [0, 1, 2, 2],
      [0, 1, 2, -1],
      [0, 1, 2, 4],
      [0, 1, 2, '3'],
    ]) {
      final restored = Learning.decode(
        jsonEncode({
          'lesson': -8,
          'challenge': 'old',
          'best': [999, -3, null],
          'drafts': {
            'latency': {'order': order, 'attempts': -7, 'showResult': true},
          },
        }),
      );
      final game = restored.challenges.current;
      expect(restored.lessons.index, 0);
      expect(game.puzzle, Puzzle.latency);
      expect(List.generate(game.tiles.length, game.tile), game.tiles);
      expect(game.attempts, 0);
      expect(game.best, isNull);
      expect(game.result, isNull);
    }
  });

  test(
    'an unreadable, newer or unavailable record is never overwritten',
    () async {
      var writes = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') throw PlatformException(code: 'unavailable');
        writes++;
        return null;
      });
      for (final book in [
        await Learning.read(),
        Learning.decode('{'),
        Learning.decode('[]'),
        Learning.decode('{"version":99,"answers":[]}'),
      ]) {
        expect(book.offlineSave, isFalse);
        book.checkpoint = 2;
        await book.save();
        expect(book.checkpoint, 2);
        expect(book.offlineSave, isFalse);
      }
      expect(writes, 0);
    },
  );

  testWidgets(
    'a stalled save can be retried and a late failure leaves the retry intact',
    (tester) async {
      final delayed = Completer<void>();
      final writes = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        writes.add(call.arguments as String);
        if (writes.length == 1) await delayed.future;
        return null;
      });
      final book = Learning()..checkpoint = 1;
      final first = book.save();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(book.storage.value, SaveState.writeFailed);
      await first;
      book.checkpoint = 2;
      await book.save();
      expect(book.storage.value, SaveState.ready);
      delayed.completeError(PlatformException(code: 'late_failure'));
      await tester.pump();
      expect(book.storage.value, SaveState.ready);
      expect(writes.map((s) => Learning.decode(s).checkpoint), [1, 2]);
    },
  );

  test('unrecognized and oversized progress records stay read-only', () async {
    var writes = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      writes++;
      return null;
    });
    for (final json in [
      '{"otherApp":true}',
      '{"version":2,"answers":"invalid","drafts":false}',
      jsonEncode({'checkpoint': 2, 'padding': ' ' * (64 * 1024)}),
    ]) {
      final book = Learning.decode(json);
      expect(book.storage.value, SaveState.unreadable);
      await book.save();
      expect(book.storage.value, SaveState.unreadable);
    }
    expect(writes, 0);
  });

  testWidgets(
    'a stalled read allows launch and a late reply leaves the session intact',
    (tester) async {
      final pending = Completer<String?>();
      var writes = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') return pending.future;
        writes++;
        return null;
      });
      final opening = Learning.read();
      await tester.pump(const Duration(seconds: 4));
      final book = await opening;
      expect(book.storage.value, SaveState.unavailable);
      book.checkpoint = 2;
      pending.complete('{"checkpoint":4}');
      await tester.pump();
      await book.save();
      expect(book.checkpoint, 2);
      expect(writes, 0);
    },
  );

  test(
    'rapid changes coalesce and a late error cannot replace the latest status',
    () async {
      final first = Completer<void>();
      final release = Completer<void>();
      final writes = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        writes.add(call.arguments as String);
        if (writes.length == 1) {
          first.complete();
          await release.future;
          throw PlatformException(code: 'write_failed');
        }
        return null;
      });
      final book = Learning()..checkpoint = 1;
      final pending = book.save();
      await first.future;
      book.checkpoint = 2;
      final second = book.save();
      book.checkpoint = 3;
      final third = book.save();
      expect(book.storage.value, SaveState.saving);
      expect(writes, hasLength(1));
      release.complete();
      await Future.wait([pending, second, third]);
      expect(writes.map((data) => Learning.decode(data).checkpoint), [1, 3]);
      expect(book.storage.value, SaveState.ready);
    },
  );

  Future<void> tap(WidgetTester tester, String text) async {
    final f = find.text(text).first;
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
  }

  testWidgets(
    'retry saves the current answer and restores Advanced after reopening',
    (tester) async {
      String? value;
      var fail = true;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') return value;
        if (fail) throw PlatformException(code: 'write_failed');
        value = call.arguments as String;
        return null;
      });
      final book = await Learning.read();
      await tester.pumpWidget(MyApp(learning: book));
      await tap(tester, 'Learn');
      await tap(tester, '03');
      await tap(tester, 'invalid');
      await tap(tester, 'Advanced');
      expect(book.storage.value, SaveState.writeFailed);
      fail = false;
      await tap(tester, 'Retry saving');
      expect(find.text('Retry saving'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      final next = await Learning.read();
      expect(next.lessons.index, 2);
      expect(next.lessons.advanced, isTrue);
      await tester.pumpWidget(MyApp(learning: next));
      await tap(tester, 'Learn');
      expect(find.text('Correct · invalid'), findsOneWidget);
      expect(find.text(next.lessons.current.advanced), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'a finished tour can resume another visit and unfinished swaps survive reopening',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      String? value;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') return value;
        value = call.arguments as String;
        return null;
      });
      final book = Learning()
        ..toured = true
        ..checkpoint = 3;
      await tester.pumpWidget(MyApp(learning: book));
      await tap(tester, 'Learn');
      await tap(tester, 'Resume guided tour');
      expect(find.textContaining('4/6'), findsOneWidget);
      await tap(tester, 'Next');
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      await tap(tester, 'Optimization challenges');
      await tap(tester, 'ADD');
      await tap(tester, 'LD ×2');
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = await Learning.read();
      expect(restored.toured, isTrue);
      expect(restored.checkpoint, 4);
      expect(restored.challenges.current.tile(0), 'LD ×2');
      expect(restored.challenges.current.attempts, 0);
      await tester.pumpWidget(MyApp(learning: restored));
      await tap(tester, 'Learn');
      await tap(tester, 'Optimization challenges');
      await tap(tester, 'Run');
      expect(find.textContaining('Target met'), findsOneWidget);
      await tap(tester, 'Reset order');
      await tap(tester, 'Cache');
      final saved = await Learning.read();
      expect(saved.challenges.index, 1);
      expect(saved.challenges.challenges.first.tile(0), 'ADD');
      expect(saved.challenges.challenges.first.solved, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
