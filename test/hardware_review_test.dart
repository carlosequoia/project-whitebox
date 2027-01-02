import 'package:flutter_test/flutter_test.dart';
import 'package:game1_betabuild/explorer/data.dart';
import 'package:game1_betabuild/explorer/glossary.dart';
import 'package:game1_betabuild/explorer/workload.dart';
import 'package:game1_betabuild/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'architecture and teaching shorthand have precise offline definitions',
    () {
      expect(specNotes['Architecture'], contains('Zen 5'));
      expect(specNotes['Architecture'], contains('codename'));
      expect(searchGlossary('Granite Ridge').first.key, 'Architecture');
      for (final term in ['ST', 'ADD', 'Core', 'FIFO', 'Retirement']) {
        final results = searchGlossary(' ${term.toLowerCase()} ').toList();
        expect(results.first.key, term);
        expect(results.map((e) => e.key).toSet(), hasLength(results.length));
      }
      expect(searchGlossary('ST').first.value, contains('store'));
      expect(searchGlossary('FIFO').first.value, contains('oldest'));
      expect(searchGlossary('Retirement').first.value, contains('visible'));
    },
  );

  test('package totals agree with the CCD, core and activity views', () {
    final ccds = dies.where((part) => part.inside == Level.ccd).length;
    final cores =
        ccds * ccdParts.where((part) => part.inside == Level.core).length;
    expect(ccds, 2);
    expect(dies.where((part) => part.inside == Level.io), hasLength(1));
    expect(cores, 12);
    expect(
      coreSites.map((site) => site.core).whereType<int>().toSet(),
      hasLength(cores),
    );
    expect(specs['Compute'], '$cores cores / ${cores * 2} threads');

    final names = coreParts.map((part) => part.name);
    expect(names, containsAll(['32 KB L1i', '48 KB L1d', '1 MB L2']));
    expect(specs['L1 cache'], '${cores * (32 + 48)} KB');
    expect(specs['L2 cache'], '$cores MB');
    expect(ccdParts.map((part) => part.name), contains('32 MB L3'));
    expect(specs['L3 cache'], '${ccds * 32} MB');
    expect(coreParts.singleWhere((part) => part.name == '6 ALUs').repeat, 6);
    expect(coreParts.singleWhere((part) => part.name == '4 AGUs').repeat, 4);
  });

  test('spec explanations have matching rows and searchable definitions', () {
    expect(specs.keys, containsAll(specNotes.keys));
    for (final key in ['Boost clock', 'TDP']) {
      expect(searchGlossary(key).first.value, specNotes[key]);
    }
    expect(searchGlossary('SMT').first.key, 'SMT');
    expect(searchGlossary('BGT').first.key, 'Branch');
  });

  testWidgets(
    'compact Specs shows rated configurations and offline references at large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final platform = tester.platformDispatcher;
      platform.textScaleFactorTestValue = 2;
      addTearDown(platform.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MyApp());
      await tester.pump();
      await tester.ensureVisible(find.text('Specs'));
      await tester.tap(find.text('Specs'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.textContaining('DDR5-3600'), findsOneWidget);
      expect(find.textContaining('24 usable'), findsOneWidget);
      expect(find.text('August 15, 2024'), findsOneWidget);
      final sources = find.text('Sources');
      await tester.ensureVisible(sources);
      await tester.pump();
      await tester.tap(sources);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final (_, _, url) in specSources) {
        final link = find.text(url);
        await tester.ensureVisible(link);
        await tester.pump();
        expect(link.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
