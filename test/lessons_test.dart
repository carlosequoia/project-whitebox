import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/cache_experiment.dart';
import 'package:game1_betabuild/explorer/glossary.dart';
import 'package:game1_betabuild/explorer/lessons.dart';
import 'package:game1_betabuild/explorer/simulation.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

import 'support/learning_store.dart';

void main() {
  test('predictions reveal the corresponding cycle or cache access', () {
    final run = CpuSimulation();
    final lessons = buildLessons();
    expect(lessons.map((l) => l.answer), [
      'ADD',
      'It gets flushed',
      'invalid',
      'Line 2',
    ]);
    for (final lesson in lessons) {
      expect(lesson.choices, contains(lesson.answer));
      expect(lesson.before, lessThan(lesson.reveal));
      for (final frame in lesson.frames) {
        if (frame.cycle case final cycle?) {
          expect(frame.note, run.cycles[cycle].caption);
        }
      }
    }
    final evidence = lessons.map((l) => l.frames[l.reveal]).toList();
    final arithmetic = run.cycles[evidence[0].cycle!];
    expect(arithmetic.states[Op.add.index], StateAtCycle.ready);
    expect(arithmetic.states[Op.mul.index], StateAtCycle.wait);
    expect(arithmetic.retired, isEmpty);
    expect(evidence[1].cycle, run.resolution);
    expect(evidence[1].rows[1].$2, 'flushed');
    expect(evidence[2].rows[1].$2, 'invalid');
    expect(evidence[2].rows[2].$2, 'X = 7');
    final access = traceCache(Workload.conflict.lines)[3];
    expect(evidence.last.cycle, isNull);
    expect(evidence.last.rows.last.$2, 'Line ${access.line}');
    expect(lessons.last.answer, 'Line ${access.victim}');
  });

  test('glossary searches names first and includes part descriptions', () {
    expect(searchGlossary(' lRu ').first.key, 'LRU');
    expect(searchGlossary('L1d').first.key, '48 KB L1d');
    expect(searchGlossary('least recently used').first.key, 'LRU');
    expect(searchGlossary('absent term'), isEmpty);
  });

  Future<void> open(WidgetTester tester, Size size) async {
    useMemoryLearningStore(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    await tap(tester, 'Learn');
  }

  testWidgets(
    'review an answer, replay the trace and open that simulator cycle',
    (tester) async {
      await open(tester, const Size(390, 820));
      await tap(tester, 'MUL');
      expect(find.textContaining('You chose MUL'), findsOneWidget);
      await tap(tester, 'Advanced');
      expect(find.textContaining('true data dependency'), findsOneWidget);
      await tap(tester, 'Beginner');
      expect(find.textContaining('both numbers'), findsOneWidget);
      await tap(tester, 'Retry');
      await tap(tester, 'ADD');
      expect(find.text('Correct · ADD'), findsOneWidget);
      await tap(tester, 'Replay');
      expect(find.text('Model cycle 2'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1400));
      await tap(tester, 'Pause');
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Model cycle 3'), findsOneWidget);
      await tap(tester, 'Resume');
      expect(find.text('Model cycle 3'), findsOneWidget);
      await tap(tester, 'Pause');
      await tester.tap(find.byTooltip('Next snapshot'));
      await tester.pump();
      expect(find.text('Model cycle 4'), findsOneWidget);
      await tap(tester, 'Simulate');
      expect(find.textContaining('Cycle 4 /'), findsOneWidget);
      await back(tester);
      expect(find.text('Correct · ADD'), findsOneWidget);
      await tap(tester, 'Next lesson');
      expect(find.text('Predicting a branch'), findsOneWidget);
      await back(tester);
      await tap(tester, 'Learn');
      expect(find.text('Predicting a branch'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'glossary, resize and completion preserve predictions on compact screens',
    (tester) async {
      const size = Size(320, 480);
      await open(tester, size);
      await tap(tester, '03');
      await tap(tester, 'invalid');
      await tap(tester, 'Glossary');
      await tester.enterText(find.byType(TextField), 'LRU');
      await tester.pump();
      expect(find.textContaining('Least recently used'), findsOneWidget);
      tester.view.physicalSize = const Size(1, 1);
      await tester.pump();
      tester.view.physicalSize = size;
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Least recently used'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'no matches here');
      await tester.pump();
      expect(find.textContaining('No matches.'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.textContaining('No matches.'), findsNothing);
      await back(tester);
      expect(find.text('Correct · invalid'), findsOneWidget);
      await tap(tester, 'Next lesson');
      await tap(tester, 'Line 2');
      await tap(tester, 'Replay');
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Cache lab · Access 4'), findsOneWidget);
      expect(find.text('Replay'), findsOneWidget);
      await tap(tester, 'Next lesson');
      await tap(tester, 'LD');
      await tap(tester, 'Next lesson');
      await tap(tester, 'It gets flushed');
      await tap(tester, 'See results');
      expect(find.text('3 of 4 correct'), findsOneWidget);
      await tap(tester, 'Working out of order');
      await tap(tester, 'Retry');
      await tap(tester, 'ADD');
      await tap(tester, 'See results');
      expect(find.text('4 of 4 correct'), findsOneWidget);
      await tap(tester, 'Start again');
      expect(find.text('Restart lessons?'), findsOneWidget);
      await tap(tester, 'Keep answers');
      expect(find.text('4 of 4 correct'), findsOneWidget);
      await tap(tester, 'Start again');
      await tap(tester, 'Clear answers');
      expect(find.text('YOUR PREDICTION'), findsOneWidget);
      expect(find.textContaining('Analyst'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = label == 'Line 2'
      ? find.widgetWithText(OutlinedButton, label)
      : find.text(label);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}
