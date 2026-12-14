// Every fill card names what it practices (plan 2026-12-06, Task 13, End state 7).
//
// A fill card can have more than one right answer: きょうは しごとが やすみ＿＿。 takes ます
// as well as the target なんです (operator report, 2026-12-06). So a grammar fill card shows
// the plain title of its grammar point under "Fill in the missing part", free, before any
// tap. The cases:
//
// - over every grammar fill card of the test course, through the app's own probe builder:
//   the cue is on screen under the label and above the sentence, it names the point (its
//   plain heading or its goal), and it never holds the card's answer or an accepted form;
// - a point whose heading holds the answer (めいし＋なら asks なら) names its goal alone;
// - a particle cloze has no grammar point, so it shows no cue line;
// - the cue is free: a right answer with the cue on screen is a clear with no hint, and
//   so is one after Show English (its rule is unchanged), while Show grammar hint stays the
//   paid hint, after which a right answer is hinted and earns no tick;
// - the lesson doc names the free cue under the card label and claims no interval or review
//   day on a result card, and the scan catches a dated line across a line break.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';

import 'support/fake_pronunciation.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _grammarDoc = _read('test/fixtures/course/jp_grammar.json');
final _catalog = ItemCatalog.fromDocs(
    _grammarDoc, _read('test/fixtures/course/jp_lessons.json'));

/// The test course row of the grammar point [id], the oracle for its goal and answers.
Map<String, dynamic> _pointOf(String id) {
  for (final lesson in (_grammarDoc['grammar'] as List).cast<Map>()) {
    for (final point in (lesson['points'] as List).cast<Map>()) {
      if (point['id'] == id) return point.cast<String, dynamic>();
    }
  }
  throw StateError('no grammar point $id in jp_grammar.json');
}

/// Every form that would give the card [probeId] of point [id] away: its answer, its
/// accepted forms and their ruby text with the readings dropped.
List<String> _answersOf(String id, String probeId) {
  final row = ((_pointOf(id)['practice']
          as List)[int.parse(probeId.substring(1))] as Map)
      .cast<String, dynamic>();
  String base(String ruby) => ruby.replaceAll(RegExp(r'\{[^}]*\}'), '');
  return [
    row['answer'] as String,
    ...((row['accepted'] as List?) ?? const []).cast<String>(),
    base(row['answer_ruby'] as String? ?? ''),
    for (final r
        in ((row['accepted_ruby'] as List?) ?? const []).cast<String>())
      base(r),
  ].where((a) => a.trim().isNotEmpty).toList();
}

String _squash(String s) => s.replaceAll(RegExp(r'\s'), '');

/// Every grammar fill card of the test course: the item and the probe a TypedFillProbe asks.
final _fillCards = [
  for (final item in _catalog.ofKind(ItemKind.grammar))
    for (final (i, p) in item.scoredProbes.indexed)
      if (p.template == 'fill') (item, p, i),
];

class _Answers {
  final List<DrillAnswer> list = [];
  void call(DrillAnswer a) => list.add(a);
}

/// The card the app's probe builder makes for the [index]th scored probe of [item].
Future<void> _pumpBuilt(WidgetTester tester, ItemDef item, int index,
    {_Answers? answers}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final build = standardProbeBuilder(
      grammar: _grammarDoc, pronunciation: FakePronunciation());
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: SingleChildScrollView(
              child: Builder(
                  builder: (context) => build(
                      context,
                      SessionProbeRequest(
                          item: item,
                          state: MasteryState.initial(item.id),
                          answered: index,
                          rotate: true,
                          onAnswer: (answers ?? _Answers()).call)))))));
  await tester.pump();
}

String? _cueOnScreen() {
  final f = find.byKey(kFillCueKey);
  if (f.evaluate().isEmpty) return null;
  return (f.evaluate().single.widget as Text).data;
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pump();
}

void main() {
  test('the test course has grammar fill cards to check', () {
    expect(_fillCards.length, greaterThan(5));
  });

  testWidgets(
      'every grammar fill card shows its point under the label, free, and never the '
      'answer', (tester) async {
    for (final (item, probe, index) in _fillCards) {
      final why = '${item.id} ${probe.id}';
      await _pumpBuilt(tester, item, index);
      expect(find.byType(TypedFillProbe), findsOneWidget, reason: why);
      final cue = _cueOnScreen();
      expect(cue, isNotNull,
          reason: '$why: a grammar fill card names its point');
      final goal = _pointOf(item.id)['goal'] as String;
      expect(
          cue!.contains(itemHeading(item)) ||
              cue.toLowerCase().contains(goal.toLowerCase()),
          isTrue,
          reason: '$why: "$cue" names the point');
      for (final a in _answersOf(item.id, probe.id)) {
        expect(_squash(cue).contains(_squash(a)), isFalse,
            reason: '$why: "$cue" gives the answer "$a" away');
      }
      // Under "Fill in the missing part", above the sentence.
      final label = tester.getTopLeft(find.text('Fill in the missing part')).dy;
      final at = tester.getTopLeft(find.byKey(kFillCueKey)).dy;
      final sentence =
          tester.getTopLeft(find.text(keepBlankWhole(probe.text))).dy;
      expect(label < at && at < sentence, isTrue, reason: why);
    }
  });

  testWidgets('the 〜んです card names its point and its reason', (tester) async {
    final (item, _, index) =
        _fillCards.firstWhere((c) => c.$1.id == 'mari.L26.1');
    await _pumpBuilt(tester, item, index);
    expect(
        _cueOnScreen(), 'plain form (ふつう)＋んです（explanation）: explain a reason');
  });

  test('a heading that holds the answer gives way to the goal alone', () {
    final item = _catalog.items.firstWhere((i) => i.id == 'mari.L35.2');
    expect(itemHeading(item), contains('なら'));
    expect(
        fillCueOf(item,
            goal: 'Give advice about a topic', answers: const ['なら']),
        'Give advice about a topic');
    expect(fillCueOf(item, answers: const ['なら']), isNull,
        reason: 'nothing left to show that keeps the answer hidden');
  });

  test('only a grammar point has a cue', () {
    for (final kind in ItemKind.values) {
      if (kind == ItemKind.grammar) continue;
      final item = _catalog.ofKind(kind).first;
      expect(fillCueOf(item, goal: 'anything', answers: const ['x']), isNull,
          reason: '$kind');
    }
  });

  testWidgets('a particle cloze has no grammar point and shows no cue line',
      (tester) async {
    final particle = _catalog.ofKind(ItemKind.particle).first;
    final index =
        particle.scoredProbes.toList().indexWhere((p) => p.template == 'cloze');
    await _pumpBuilt(tester, particle, index);
    expect(find.text('Fill in the missing part'), findsOneWidget);
    expect(find.byKey(kFillCueKey), findsNothing);
  });

  group('the cue is free and Show grammar hint stays paid', () {
    final (item, probe, index) =
        _fillCards.firstWhere((c) => c.$1.id == 'mari.L26.1');

    Future<DrillAnswer> answerRight(WidgetTester tester,
        {List<String> taps = const []}) async {
      final answers = _Answers();
      await _pumpBuilt(tester, item, index, answers: answers);
      expect(_cueOnScreen(), isNotNull);
      for (final t in taps) {
        await _tap(tester, t);
      }
      await tester.enterText(find.byType(TextField), probe.answer);
      await tester.pump();
      await _tap(tester, 'Check');
      expect(answers.list, hasLength(1));
      return answers.list.single;
    }

    testWidgets('a right answer with the cue on screen is a clear',
        (tester) async {
      final a = await answerRight(tester);
      expect(a.grade, Grade.clear);
      expect(a.hintLevel, 0);
    });

    testWidgets(
        'Show English keeps its rule: a right answer after it is a clear',
        (tester) async {
      final a = await answerRight(tester, taps: ['Show English']);
      expect(a.grade, Grade.clear);
      expect(a.hintLevel, 0);
    });

    testWidgets('a right answer after Show grammar hint is hinted, no tick',
        (tester) async {
      final a = await answerRight(tester, taps: ['Show grammar hint']);
      expect(a.grade, Grade.hinted);
      expect(a.hintLevel, 1);
    });
  });

  group('the lesson doc teaches the cue and no review date on a result card',
      () {
    // docs/japanese-lessons.md is in no plan task's file list, so this scan keeps it with the
    // code: the result card names no next review (#324) and the fill card shows a free cue.
    // The doc wraps its lines, so the scan reads it with every run of white space as one space.
    String flat(String s) => s.replaceAll(RegExp(r'\s+'), ' ');
    final dated = RegExp(
        r'shows the (new |next )?interval|next review in|no day shows',
        caseSensitive: false);
    final doc = flat(File('docs/japanese-lessons.md').readAsStringSync());

    test('the doc claims no interval and no review day on a result card', () {
      expect(dated.allMatches(doc).map((m) => m.group(0)), isEmpty);
      expect(doc, contains('Clear shows no review date (#324).'));
    });

    test('the doc names the free cue under the card label', () {
      expect(doc, contains('under "Fill in the missing part", free'));
      expect(doc, contains('never the answer; a particle card shows none'));
      expect(doc, contains('`fillCueOf`'));
    });

    test('the scan catches a dated line across a line break and passes #324',
        () {
      for (final line in [
        'Clear shows the new interval, except when the item waits\n'
            'for a surprise check: then no day shows.',
        'Clear shows the\nnew interval',
        'the card says "Next review in 3 days."',
        'then no day\nshows',
      ]) {
        expect(dated.hasMatch(flat(line)), isTrue, reason: line);
      }
      for (final line in [
        'No result card names a next review (#324): a learning item shows no dates.',
        'Clear shows no review date (#324).',
        'within `loadSpreadFraction` of the interval',
      ]) {
        expect(dated.hasMatch(flat(line)), isFalse, reason: line);
      }
    });
  });
}
