import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:game1_betabuild/explorer/learning.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/learning_store.dart';

void main() {
  testWidgets(
    'offline progress uses the learning channel and tolerates unavailability',
    (tester) async {
      const channel = MethodChannel('cpu_explorer/learning');
      final messenger = tester.binding.defaultBinaryMessenger;
      String? saved;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'read') return saved;
        saved = call.arguments as String;
        return null;
      });
      final book = Learning()..checkpoint = 3;
      await book.save();
      expect((await Learning.read()).checkpoint, 3);
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'unavailable'),
      );
      await book.save();
      expect(book.offlineSave, isFalse);
    },
  );
  test(
    'local learning records preserve earned badges and reject corrupt data',
    () {
      final book = Learning()
        ..checkpoint = 4
        ..perfect = true;
      book.lessons.answers[0] = book.lessons.current.answer;
      book.challenges.current.best = book.challenges.current.puzzle.target;
      final next = Learning.decode(book.encode());
      expect(next.checkpoint, 4);
      expect(next.badges, contains('Analyst'));
      expect(next.lessons.correct, 1);
      expect(next.challenges.solved, 1);
      expect(Learning.decode('wrong').checkpoint, 0);
      expect(Learning.decode('{"checkpoint":91}').checkpoint, 5);
    },
  );

  testWidgets(
    'guided tour steps through both die branches and earns Explorer',
    (tester) async {
      useMemoryLearningStore(tester);
      final book = Learning();
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MyApp(learning: book));
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }

      await tap('Learn');
      await tap('Guided tour');
      for (int i = 1; i <= 5; i++) {
        await tap('Next');
        expect(book.checkpoint, i);
      }
      await tap('Previous');
      await tap('Next');
      await tap('Finish');
      expect(book.toured, isTrue);
      expect((await Learning.read()).toured, isTrue);
      expect(find.textContaining('Explorer'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
