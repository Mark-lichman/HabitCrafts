// Tap a word for its English (plan 2026-12-06, Task 15, #325, End state 8).
//
// A card's Japanese sentence spaces its words, so each chunk looks up the course word it
// starts with, after a trailing particle or a verb or sentence ending. The cases:
//
// - the lookup over the test course: a noun with its particle, a verb in its ます, て and
//   dictionary forms, an adjective with なんです and んです, and plain text for a chunk with
//   no course word, a chunk that only starts with one (ほんとうに is not ほん), and the blank;
// - a tap never shows the card's answer: on every fill and choose card of the test course
//   the blank chunk stays plain, and a word card's own word stays plain in any sentence;
// - in the Review session a tap shows the word's English in a small popup, and a right
//   answer after it is written hinted and shows the hinted line (#319), in write, pick,
//   say and a self-graded reveal; the same right answer with no tap is a clear (the
//   control); the blank is no tap target; a tap after a first wrong carries to the second
//   try; and a probe with no scope draws plain text;
// - `afterWordGloss` turns a clear into hinted at hint level 1 and keeps every other grade.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/pronunciation_service.dart'
    show Judgement;
import 'package:habit_craft/quiet_room/word_gloss.dart';

import 'support/fake_pronunciation.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));
final _glossary = WordGlossary.fromCatalog(_catalog);

/// The 〜んです point: p0 is the fill card いぬが すき＿＿。, p1 the choose card みずを ＿＿んです。.
final _nde = _catalog.byId('mari.L26.1')!;
ProbeDef _probe(ItemDef item, String id) =>
    item.probes.firstWhere((p) => p.id == id);

const int _today = 300;
DateTime _at(int day) => dayStart(day).add(const Duration(hours: 6));

DayPlan _planOf(ItemDef item) => DayPlan(
      day: _today,
      builtAtUtc: _at(_today).toUtc(),
      entries: [
        QueueEntry(
            itemId: item.id,
            kind: item.kind,
            section: PlanSection.practice,
            costSeconds: 10,
            wasDue: true,
            lesson: item.lesson),
      ],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.none,
      stretchOffer: false,
      stretchEntries: const [],
      catchUpOffer: false,
      catchUpEntries: const [],
    );

/// A Review session over one entry of [item], asked on the card [card] builds.
Future<JpStoreMemory> _session(WidgetTester tester, ItemDef item,
    Widget Function(SessionProbeRequest r) card) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = JpStoreMemory();
  final plan = _planOf(item);
  await store.putDay(DayRecord(day: _today, plan: plan.encode(), position: 0));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        plan: plan,
        store: store,
        clock: FixedClock(_at(_today)),
        catalog: _catalog,
        probeBuilder: (context, r) => card(r),
      ),
    ),
  ));
  await _settle(tester);
  return store;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

/// Taps the word [chunk] inside the card's sentence.
Future<void> _tapWord(WidgetTester tester, String chunk) async {
  await tester.tapOnText(find.textRange.ofSubstring(chunk));
  await _settle(tester);
}

String? _popup() {
  final f = find.byKey(kWordGlossPopupKey);
  if (f.evaluate().isEmpty) return null;
  return (f.evaluate().single.widget as Text).data;
}

Widget _fill(SessionProbeRequest r) => TypedFillProbe(
    item: r.item,
    probe: _probe(r.item, 'p0'),
    state: r.state,
    checkItem: {'answer': _probe(r.item, 'p0').answer},
    onAnswer: r.onAnswer);

Future<void> _typeRight(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'なんです');
  await _tap(tester, 'Check');
}

Future<Attempt> _only(JpStoreMemory store) async {
  final all = await store.attempts();
  expect(all, hasLength(1));
  return all.single;
}

void main() {
  group('the lookup', () {
    test('finds the course word a chunk starts with', () {
      String? en(String chunk) => _glossary.lookup(chunk)?.gloss;
      expect(en('いぬが'), 'dog', reason: 'a noun with its particle');
      expect(en('みずを'), 'water');
      expect(en('ねこ。'), 'cat', reason: 'punctuation is dropped');
      expect(en('のむ'), 'to drink', reason: 'a dictionary form');
      expect(en('のんで'), 'to drink', reason: 'the て form of のむ');
      expect(en('のみます'), 'to drink', reason: 'the ます form of のむ');
      expect(en('のむんです'), 'to drink', reason: 'a verb before んです');
      expect(en('たべて'), 'eat', reason: 'the て form of たべます');
      expect(en('たべない'), 'eat');
      expect(en('よんで'), 'read', reason: 'the て form of よみます');
      expect(en('いって'), 'go', reason: 'いく takes って');
      expect(en('きて'), 'come', reason: 'きます is くる');
      expect(en('べんきょうして'), 'study');
      expect(en('すきなんです'), 'like', reason: 'a な adjective before なんです');
      expect(en('いたいんです'), 'it hurts', reason: 'いたいです without です');
      expect(en('たかくない'), 'expensive, tall', reason: 'an い adjective');
      expect(en('がっこうから'), 'school', reason: 'a two-kana particle');
      expect(en('はし'), 'bridge / chopsticks',
          reason: 'one spelling, two words');
    });

    test("a verb's other reading never shadows a real form, in either order",
        () {
      // かいます (buy) may read as the ichidan かいる, whose て form かいて is the real て
      // form of かきます (write). かえります (go home) may read as godan かえる and as
      // ichidan かえる, whose かえて is the real て form of かえます (change).
      for (final words in const [
        [
          (kana: 'かいます', gloss: 'buy'),
          (kana: 'かきます', gloss: 'write'),
          (kana: 'かえります', gloss: 'go home'),
          (kana: 'かえます', gloss: 'change'),
        ],
        [
          (kana: 'かきます', gloss: 'write'),
          (kana: 'かいます', gloss: 'buy'),
          (kana: 'かえます', gloss: 'change'),
          (kana: 'かえります', gloss: 'go home'),
        ],
      ]) {
        final g = WordGlossary(words);
        final order = words.map((w) => w.kana).join(', ');
        expect(g.lookup('かいて')?.gloss, 'write', reason: order);
        expect(g.lookup('かって')?.gloss, 'buy', reason: order);
        expect(g.lookup('かえて')?.gloss, 'change', reason: order);
        expect(g.lookup('かえって')?.gloss, 'go home', reason: order);
      }
      // A dictionary-form かえる (go home) may be godan or ichidan, so neither reading is
      // its own: the real かえて of かえます wins, listed after it.
      final dict = WordGlossary(const [
        (kana: 'かえる', gloss: 'to go home'),
        (kana: 'かえます', gloss: 'change'),
      ]);
      expect(dict.lookup('かえて')?.gloss, 'change');
      expect(dict.lookup('かえって')?.gloss, 'to go home');
      expect(dict.lookup('かえる')?.gloss, 'to go home',
          reason: 'its own kana is the first tier');
      // An unclaimed form of the other reading still names its verb.
      expect(
          WordGlossary(const [(kana: 'かいます', gloss: 'buy')])
              .lookup('かいて')
              ?.gloss,
          'buy');
    });

    test('a chunk with no course word is plain', () {
      expect(_glossary.lookup('ください'), isNull);
      expect(_glossary.lookup('この'), isNull);
      expect(_glossary.lookup('ほんとうに'), isNull,
          reason: 'it starts with ほん, but what is left is no ending');
      expect(_glossary.lookup('。'), isNull);
      expect(_glossary.lookup('すき＿＿。'), isNull, reason: 'the blank');
      expect(_glossary.lookup('＿＿んです。'), isNull, reason: 'the blank');
    });

    test('a hidden form stays plain', () {
      expect(_glossary.lookup('いぬが', hidden: {'いぬ'}), isNull);
      expect(_glossary.lookup('のんで', hidden: {'のむ'}), isNull,
          reason: 'a form of the hidden word');
      expect(_glossary.lookup('のんで', hidden: {'のんで'}), isNull);
      expect(_glossary.lookup('いぬが', hidden: {'ねこ'})?.gloss, 'dog');
    });
  });

  group('a tap never shows the card answer', () {
    test('the blank of every fill and choose card of the test course is plain',
        () {
      var cards = 0;
      for (final item in _catalog.items) {
        final hidden = glossHiddenOf(item);
        for (final p in item.probes) {
          if (!RegExp(r'[＿_]').hasMatch(p.text)) continue;
          cards++;
          for (final chunk in p.text.split(RegExp(r'[\s　]+'))) {
            final m = _glossary.lookup(chunk, hidden: hidden);
            if (RegExp(r'[＿_]').hasMatch(chunk)) {
              expect(m, isNull,
                  reason: '${item.id} ${p.id}: "$chunk" holds the blank');
            }
            if (m != null) {
              expect(hidden.contains(m.kana), isFalse,
                  reason: '${item.id} ${p.id}: "$chunk" glosses an answer');
              expect(m.gloss, isNot(contains(p.answer)),
                  reason: '${item.id} ${p.id}: "$chunk" shows the answer');
            }
          }
        }
      }
      expect(cards, greaterThan(10));
    });

    test("a word card's own word is plain in any sentence", () {
      final words = _catalog.ofKind(ItemKind.word);
      expect(words, isNotEmpty);
      for (final w in words) {
        final hidden = glossHiddenOf(w);
        expect(hidden, contains(w.title));
        expect(_glossary.lookup('${w.title}が', hidden: hidden), isNull,
            reason: '${w.id} ${w.title}');
        expect(_glossary.lookup(w.title, hidden: hidden), isNull,
            reason: '${w.id} ${w.title}');
      }
    });
  });

  group('in the Review session', () {
    testWidgets(
        'a tap shows the English in a small popup, and a right answer after it is '
        'hinted with the hinted line (write)', (tester) async {
      final store = await _session(tester, _nde, _fill);
      expect(find.text('いぬが すき＿＿。'), findsOneWidget,
          reason: 'the sentence reads as before');
      expect(_popup(), isNull);
      await _tapWord(tester, 'いぬが');
      expect(_popup(), 'dog');

      await _typeRight(tester);
      expect(find.text('Right with a hint'), findsOneWidget);
      expect(find.text(kHintNoTick), findsOneWidget,
          reason: 'the #319 hinted line');
      expect(find.text(kRightTitle), findsNothing);
      final a = await _only(store);
      expect(a.grade, Grade.hinted);
      expect(a.hintLevel, 1);
      expect(a.lookedAtLesson, isFalse);
      expect(creditOf(a), AnswerCredit.none, reason: 'no tick');
    });

    testWidgets('the control: the same right answer with no tap is a clear',
        (tester) async {
      final store = await _session(tester, _nde, _fill);
      await _typeRight(tester);
      expect(find.text(kRightTitle), findsOneWidget);
      final a = await _only(store);
      expect(a.grade, Grade.clear);
      expect(creditOf(a), AnswerCredit.earned);
    });

    testWidgets('the blank is no tap target, so a tap there marks nothing',
        (tester) async {
      final store = await _session(tester, _nde, _fill);
      await _tapWord(tester, 'すき＿＿。');
      expect(_popup(), isNull);
      await _typeRight(tester);
      expect((await _only(store)).grade, Grade.clear);
    });

    testWidgets('a pick after a tap is hinted (pick)', (tester) async {
      final probe = _probe(_nde, 'p1');
      expect(probe.template, 'choose');
      final store = await _session(
          tester,
          _nde,
          (r) => ChooseProbe(
              item: r.item,
              probe: probe,
              state: r.state,
              options: const ['のむ', 'のみます', 'のんで'],
              onAnswer: r.onAnswer));
      await _tapWord(tester, 'みずを');
      expect(_popup(), 'water');
      await _tap(tester, 'のむ');
      expect(find.text('Right with a hint'), findsOneWidget);
      expect((await _only(store)).grade, Grade.hinted);
    });

    testWidgets('a spoken right answer after a tap is hinted (say)',
        (tester) async {
      final pron = FakePronunciation();
      final say = _probe(_nde, sayCardId('p0'));
      final store = await _session(
          tester,
          _nde,
          (r) => SayCardProbe(
              item: r.item,
              probe: say,
              state: r.state,
              pronunciation: pron,
              onAnswer: r.onAnswer));
      await _tapWord(tester, 'いぬが');
      expect(_popup(), 'dog');
      await _tap(tester, 'Say it');
      pron.answer(Judgement.correct);
      await _settle(tester);
      expect(find.text('Right with a hint'), findsOneWidget);
      final a = await _only(store);
      expect(a.grade, Grade.hinted);
      expect(a.spokenClose, isFalse);
    });

    testWidgets('a Got it after a tap is hinted (a self-graded reveal)',
        (tester) async {
      final (item, probe) = [
        for (final i in _catalog.ofKind(ItemKind.conjugation))
          for (final p in i.scoredProbes)
            if (p.template != kSayCardTemplate &&
                _glossary.lookup(p.text, hidden: glossHiddenOf(i)) != null)
              (i, p)
      ].first;
      final store = await _session(
          tester,
          item,
          (r) => ConjugationProbe(
              item: r.item,
              probe: probe,
              state: r.state,
              onAnswer: r.onAnswer));
      await _tapWord(tester, probe.text);
      expect(_popup(), isNotNull);
      await _tap(tester, 'Show answer');
      await _tap(tester, 'Got it');
      expect(find.text('Right with a hint'), findsOneWidget);
      expect((await _only(store)).grade, Grade.hinted);
    });

    testWidgets('a tap before a first wrong carries to the second try',
        (tester) async {
      final store = await _session(tester, _nde, _fill);
      await _tapWord(tester, 'いぬが');
      await tester.enterText(find.byType(TextField), 'です');
      await _tap(tester, 'Check');
      expect(find.text(kOneMoreTry), findsOneWidget);
      await _typeRight(tester);
      final all = await store.attempts();
      expect([for (final a in all) a.grade], [Grade.wrong, Grade.hinted]);
      expect(all.last.hintLevel, 1);
    });
  });

  testWidgets('with no scope the sentence is plain text', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TypedFillProbe(
                item: _nde,
                probe: _probe(_nde, 'p0'),
                state: MasteryState.initial(_nde.id),
                checkItem: const {'answer': 'なんです'},
                onAnswer: (_) {}))));
    await tester.pump();
    await tester.tapOnText(find.textRange.ofSubstring('いぬが'));
    await tester.pump();
    expect(_popup(), isNull);
  });

  group('afterWordGloss', () {
    DrillAnswer draft(Grade g, {int hintLevel = 0, bool spokenClose = false}) =>
        DrillAnswer(
            itemId: 'x',
            probeId: 'p0',
            template: 'fill',
            grade: g,
            selfGraded: false,
            hintLevel: hintLevel,
            spokenClose: spokenClose);

    test('a clear is hinted at hint level 1', () {
      final d = afterWordGloss(draft(Grade.clear));
      expect(d.grade, Grade.hinted);
      expect(d.hintLevel, 1);
      expect(d.lookedAtLesson, isFalse);
    });

    test('every other grade is kept, and a spoken close loses its mark', () {
      for (final g in [Grade.wrong, Grade.self, Grade.unscored, Grade.hinted]) {
        expect(afterWordGloss(draft(g)).grade, g);
      }
      expect(afterWordGloss(draft(Grade.hinted, hintLevel: 2)).hintLevel, 2);
      final close = afterWordGloss(draft(Grade.hinted, spokenClose: true));
      expect(close.grade, Grade.hinted);
      expect(close.spokenClose, isFalse);
    });
  });
}
