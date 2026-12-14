// Widget tests for the word card and probe fixes (plan 2026-12-11, Task 3).
//
// #388: the word card shows Skip before the reveal, as the typed probe does. Skip is
// unscored, so the session says "Not counted" and "It comes back later in this part."
//
// #389: if the last hint step shows the answer, the card counts as revealed. It shows no
// second Show me, no second answer line and no Knew it, and its one mark says the answer was
// shown. A word with no hint steps still grades Knew it as right.
//
// #391: on a choice card's second try, the first wrong choice is marked and disabled.
//
// #393: a fill blank never breaks across a line, and an item picture sits in a framed light
// card, in either theme.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart'
    show LessonCatalog, coursePicture, wordPicture;

import 'course_fixture.dart' show FixtureCourseSource;
import 'jp_screen_harness.dart' show holdHttpRequests;
import 'support/fake_pronunciation.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// A grammar point with a choose card (p1) and a fill card.
final _nde = _catalog.byId('mari.L26.1')!;

/// The first course word with a card recall probe.
final _courseWord = _catalog
    .ofKind(ItemKind.word)
    .firstWhere((w) => w.probes.any((p) => p.template == 'card'));

ProbeDef _probe(ItemDef item, String id) =>
    item.probes.firstWhere((p) => p.id == id);

ProbeDef _cardOf(ItemDef item) =>
    item.probes.firstWhere((p) => p.template == 'card');

final _word = ItemDef(
  id: 'L30_02',
  kind: ItemKind.word,
  title: 'かばん',
  prereqLevel: 1,
  lesson: 30,
  probes: const [
    ProbeDef(
        id: 'card',
        template: 'card',
        text: 'bag',
        answer: 'かばん',
        selfGraded: true),
    ProbeDef(
        id: 'spoken',
        template: 'spoken',
        text: 'bag',
        answer: 'かばん',
        production: true),
    ProbeDef(
        id: 'typed',
        template: 'typed',
        text: 'bag',
        answer: 'かばん',
        production: true),
  ],
);

const _fillProbe = ProbeDef(
    id: 'p1',
    template: 'fill',
    text: 'きょうは しごとが やすみ＿＿。',
    answer: 'なんです',
    production: true);

final _fillItem = ItemDef(
  id: 'mari.L26.1',
  kind: ItemKind.grammar,
  title: '〜んです',
  prereqLevel: 2,
  lesson: 26,
  probes: const [_fillProbe],
);

const _chooseProbe = ProbeDef(
    id: 'p0', template: 'choose', text: 'あした テストが ＿＿んです。', answer: 'ある');
const _chooseOptions = ['ある', 'あります', 'あって'];

final _chooseItem = ItemDef(
  id: 'mari.L26.1',
  kind: ItemKind.grammar,
  title: '〜んです',
  prereqLevel: 2,
  lesson: 26,
  probes: const [_chooseProbe],
);

class _Answers {
  final List<DrillAnswer> list = [];
  void call(DrillAnswer a) => list.add(a);
  DrillAnswer get single {
    expect(list, hasLength(1), reason: 'exactly one answer reported');
    return list.single;
  }
}

Future<void> _pump(WidgetTester tester, Widget probe,
    {ThemeData? theme}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: theme, home: Scaffold(body: SingleChildScrollView(child: probe))));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pump();
}

bool _shows(String text) => find.text(text).evaluate().isNotEmpty;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
}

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

/// A session over one entry of [item], asked on the card [card] builds.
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

/// The choice button that shows [option].
OutlinedButton _choice(WidgetTester tester, String option) =>
    tester.widget<OutlinedButton>(find.ancestor(
        of: find.text(option), matching: find.byType(OutlinedButton)));

void main() {
  setUpAll(holdHttpRequests);

  group('#388: the word card has Skip before the reveal', () {
    late _Answers answers;

    Future<void> open(WidgetTester tester) async {
      answers = _Answers();
      await _pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _probe(_word, 'card'),
              state: MasteryState.initial('L30_02'),
              pronunciation: FakePronunciation(),
              hintSteps: const ['Starts with 「か」', 'かばん'],
              onAnswer: answers.call));
    }

    testWidgets('Skip shows beside Show me, and is unscored on the card',
        (tester) async {
      await open(tester);
      expect(_shows('Show me'), isTrue);
      await _tap(tester, 'Skip');
      final a = answers.single;
      expect(a.probeId, 'card');
      expect(a.template, 'card');
      expect(a.grade, Grade.unscored);
      expect(a.revealed, isFalse);
      expect(a.answerShown, isFalse);
      expect(a.hintLevel, 0);
      expect(_shows('Skip'), isFalse, reason: 'one answer per card');
      expect(_shows('かばん'), isFalse,
          reason: 'a skipped card keeps its answer hidden for its return');
    });

    testWidgets('Skip after a partial hint is still unscored', (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'Skip');
      expect(answers.single.grade, Grade.unscored);
      expect(answers.single.hintLevel, 1);
    });

    testWidgets('after Show me there is no Skip, only the marks',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Show me');
      expect(_shows('Skip'), isFalse);
      expect(_shows('Knew it'), isTrue);
      expect(_shows('Not yet'), isTrue);
    });

    testWidgets(
        'in the session, Skip says Not counted and that the card comes back',
        (tester) async {
      final pron = FakePronunciation();
      final store = await _session(
          tester,
          _courseWord,
          (r) => WordRecallProbe(
              item: r.item,
              probe: _cardOf(r.item),
              state: r.state,
              pronunciation: pron,
              onAnswer: r.onAnswer));
      expect(_shows('Think of the word, then check'), isTrue);
      final skip = find.text('Skip');
      expect(skip, findsOneWidget);
      await tester.ensureVisible(skip);
      await tester.tap(skip);
      await _settle(tester);
      expect(_shows('Not counted'), isTrue);
      expect(_shows('It comes back later in this part.'), isTrue);
      final a = (await store.attempts()).single;
      expect(a.grade, Grade.unscored);
      expect(a.template, 'card');
    });
  });

  group('#389: the last hint step reveals the card', () {
    late _Answers answers;

    Future<void> open(WidgetTester tester, {List<String>? steps}) async {
      answers = _Answers();
      await _pump(
          tester,
          WordRecallProbe(
              item: _word,
              probe: _probe(_word, 'card'),
              state: MasteryState.initial('L30_02'),
              pronunciation: FakePronunciation(),
              hintSteps: steps,
              onAnswer: answers.call));
    }

    testWidgets(
        'after the last step: no Show me, one answer line, no Knew it, and Not yet '
        'says the answer was shown', (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      expect(_shows('Show me'), isTrue,
          reason: 'a partial hint reveals nothing');
      await _tap(tester, 'More');
      expect(find.text('かばん'), findsOneWidget,
          reason: 'the ladder showed the answer, once');
      expect(_shows('Show me'), isFalse, reason: 'no second Show me');
      expect(_shows('Knew it'), isFalse, reason: 'Knew it cannot count now');
      expect(_shows('Skip'), isFalse, reason: 'the card is revealed');
      await _tap(tester, 'Not yet');
      final a = answers.single;
      expect(a.grade, Grade.wrong);
      expect(a.hintLevel, 2);
      expect(a.revealed, isTrue);
      expect(a.answerShown, isTrue);
      expect(find.text('かばん'), findsOneWidget,
          reason: 'no duplicate answer line after the mark');
      expect(_shows(kAnswerShownVerdict), isTrue,
          reason: 'the learner is told the answer was shown');
    });

    testWidgets('the default ladder reveals the card on its last rung too',
        (tester) async {
      await open(tester);
      await _tap(tester, 'Give me a hint');
      await _tap(tester, 'More');
      expect(_shows('Show me'), isFalse);
      expect(_shows('Knew it'), isFalse);
    });

    testWidgets('a word with no hint steps still grades Knew it as right',
        (tester) async {
      await open(tester, steps: const []);
      expect(_shows('Give me a hint'), isFalse);
      await _tap(tester, 'Show me');
      expect(find.text('かばん'), findsOneWidget);
      await _tap(tester, 'Knew it');
      final a = answers.single;
      expect(a.grade, Grade.clear);
      expect(a.hintLevel, 0);
      expect(a.revealed, isTrue);
    });

    testWidgets('a plain Show me then Knew it stays clear', (tester) async {
      await open(tester);
      await _tap(tester, 'Show me');
      expect(find.text('かばん'), findsOneWidget);
      await _tap(tester, 'Knew it');
      expect(answers.single.grade, Grade.clear);
    });
  });

  group('#391: the first wrong choice is marked and disabled on the second try',
      () {
    Widget choose(_Answers answers, MasteryState state, int presentation) =>
        KeyedSubtree(
          key: ValueKey('presentation-$presentation'),
          child: ChooseProbe(
              item: _chooseItem,
              probe: _chooseProbe,
              state: state,
              options: _chooseOptions,
              onAnswer: answers.call),
        );

    testWidgets('the fresh card for the same entry rules the wrong pick out',
        (tester) async {
      final state = MasteryState.initial(_chooseItem.id);
      final first = _Answers();
      await _pump(tester, choose(first, state, 1));
      for (final o in _chooseOptions) {
        expect(_choice(tester, o).onPressed, isNotNull);
      }
      await _tap(tester, 'あります');
      expect(first.single.grade, Grade.wrong);

      final second = _Answers();
      await _pump(tester, choose(second, state, 2));
      expect(_choice(tester, 'あります').onPressed, isNull,
          reason: 'the first wrong choice is disabled');
      expect(find.byKey(kRuledOutChoiceKey), findsOneWidget,
          reason: 'the first wrong choice is marked');
      expect(
          find.descendant(
              of: find.byKey(kRuledOutChoiceKey), matching: find.text('あります')),
          findsOneWidget);
      expect(_choice(tester, 'ある').onPressed, isNotNull);
      expect(_choice(tester, 'あって').onPressed, isNotNull);
      await tester.tap(find.text('あります'));
      await tester.pump();
      expect(second.list, isEmpty, reason: 'a disabled choice answers nothing');
      await _tap(tester, 'ある');
      expect(second.single.grade, Grade.clear);
    });

    testWidgets(
        'a later card of the same entry with a new state rules nothing out',
        (tester) async {
      final first = _Answers();
      await _pump(
          tester, choose(first, MasteryState.initial(_chooseItem.id), 1));
      await _tap(tester, 'あります');
      // The session reloads the state after a saved wrong: a later return is a fresh card.
      final later =
          MasteryState(itemId: _chooseItem.id, status: MasteryStatus.learning);
      await _pump(tester, choose(_Answers(), later, 2));
      expect(find.byKey(kRuledOutChoiceKey), findsNothing);
      for (final o in _chooseOptions) {
        expect(_choice(tester, o).onPressed, isNotNull);
      }
    });

    testWidgets('a wrong second try rules nothing out on the card after it',
        (tester) async {
      final state = MasteryState.initial(_chooseItem.id);
      await _pump(tester, choose(_Answers(), state, 1));
      await _tap(tester, 'あります');
      await _pump(tester, choose(_Answers(), state, 2));
      await _tap(tester, 'あって');
      await _pump(tester, choose(_Answers(), state, 3));
      expect(find.byKey(kRuledOutChoiceKey), findsNothing);
    });

    testWidgets('in the session, the second try disables the first wrong pick',
        (tester) async {
      final probe = _probe(_nde, 'p1');
      expect(probe.template, 'choose');
      final wrong = ['のむ', 'のみます', 'のんで'].firstWhere((o) => o != probe.answer);
      final store = await _session(
          tester,
          _nde,
          (r) => ChooseProbe(
              item: r.item,
              probe: probe,
              state: r.state,
              options: const ['のむ', 'のみます', 'のんで'],
              onAnswer: r.onAnswer));
      await tester.tap(find.text(wrong));
      await _settle(tester);
      expect(_shows(kOneMoreTry), isTrue);
      expect(_choice(tester, wrong).onPressed, isNull);
      expect(find.byKey(kRuledOutChoiceKey), findsOneWidget);
      await tester.tap(find.text(wrong));
      await _settle(tester);
      expect(await store.attempts(), hasLength(1),
          reason: 'the ruled-out choice cannot use up the second try');
      await tester.tap(find.text(probe.answer));
      await _settle(tester);
      final all = await store.attempts();
      expect(all, hasLength(2));
      expect(all.last.grade, Grade.hinted, reason: 'a right second try');
    });
  });

  group('#393: the blank and the pictures', () {
    testWidgets('a fill blank never breaks across a line, at any width',
        (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      var checked = 0;
      for (var width = 120.0; width <= 520; width += 4) {
        await tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                        width: width,
                        child: TypedFillProbe(
                            item: _fillItem,
                            probe: _fillProbe,
                            state: MasteryState.initial(_fillItem.id),
                            checkItem: const {'answer': 'なんです'},
                            onAnswer: (_) {}))))));
        final paragraph = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere((p) => p.text.toPlainText().contains('＿'));
        final text = paragraph.text.toPlainText();
        final tops = <double>{};
        for (var i = 0; i < text.length; i++) {
          if (text[i] != '＿') continue;
          final boxes = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1));
          for (final b in boxes) {
            tops.add(b.top);
          }
        }
        expect(tops, hasLength(1),
            reason: 'at width $width the blank sits on one line');
        checked++;
      }
      expect(checked, greaterThan(50));
    });

    testWidgets('the blank still reads as before', (tester) async {
      const wordJoiner = '\u{2060}';
      expect(wordJoiner.runes.single, 0x2060);
      expect(keepBlankWhole('やすみ＿＿。').replaceAll(wordJoiner, ''), 'やすみ＿＿。');
      expect(keepBlankWhole('no blank here'), 'no blank here');
      expect(keepBlankWhole('a ___ b'), 'a _${wordJoiner}_${wordJoiner}_ b');
    });

    for (final dark in [false, true]) {
      final themeName = dark ? 'dark' : 'light';
      testWidgets('a word picture sits in a framed light card ($themeName)',
          (tester) async {
        await _pump(
            tester,
            WordRecallProbe(
                item: _word,
                probe: _probe(_word, 'card'),
                state: MasteryState.initial('L30_02'),
                pronunciation: FakePronunciation(),
                picture: wordPicture('L30_02'),
                onAnswer: (_) {}),
            theme: dark ? ThemeData.dark() : ThemeData.light());
        await _loadPicture(tester, wordPicture('L30_02'));
        _expectFramed(tester);
      });

      testWidgets('a say card picture sits in a framed light card ($themeName)',
          (tester) async {
        await _pump(
            tester,
            SayCardProbe(
                item: _word,
                probe: const ProbeDef(
                    id: kWordSayCardId,
                    template: kSayCardTemplate,
                    text: 'bag',
                    answer: 'かばん',
                    production: true),
                state: MasteryState.initial('L30_02'),
                pronunciation: FakePronunciation(),
                picture: wordPicture('L30_02'),
                onAnswer: (_) {}),
            theme: dark ? ThemeData.dark() : ThemeData.light());
        await _loadPicture(tester, wordPicture('L30_02'));
        _expectFramed(tester);
      });
    }

    Widget wordCard(String picture) => WordRecallProbe(
        item: _word,
        probe: _probe(_word, 'card'),
        state: MasteryState.initial('L30_02'),
        pronunciation: FakePronunciation(),
        picture: picture,
        onAnswer: (_) {});

    testWidgets('a picture that still loads shows no frame', (tester) async {
      // A file name no other test loads, so the image cache holds no copy of it.
      await _pump(tester, wordCard('still_loading.webp'));
      expect(find.byType(Image), findsOneWidget);
      expect(find.byKey(kItemPictureFrameKey), findsNothing,
          reason: 'no empty frame while the picture loads');
      await _loadPicture(tester, 'still_loading.webp');
      _expectFramed(tester);
    });

    testWidgets('a picture that fails to load shows nothing, frame and all',
        (tester) async {
      LessonCatalog.useSourceForTest(const _NoPictureSource());
      addTearDown(
          () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
      await _pump(tester, wordCard(wordPicture('L30_02')));
      var failed = false;
      await _loadPicture(tester, wordPicture('L30_02'),
          onError: (_, __) => failed = true);
      expect(failed, isTrue, reason: 'the picture bytes do not decode');
      expect(find.byKey(kItemPictureFrameKey), findsNothing);
      expect(find.byType(RawImage), findsNothing);
    });
  });
}

/// Decodes [file]'s course picture for the card on screen, then draws the next frame. A
/// widget test decodes only inside runAsync.
Future<void> _loadPicture(WidgetTester tester, String file,
    {ImageErrorListener? onError}) async {
  await tester.runAsync(() => precacheImage(
      coursePicture(file), tester.element(find.byType(Image)),
      onError: onError));
  await tester.pump();
}

/// Bytes that are no picture, so every decode of them fails.
final Uint8List _notAPicture = Uint8List.fromList(const [0, 1, 2, 3]);

/// The made-up course, with every picture failing to load.
class _NoPictureSource extends FixtureCourseSource {
  const _NoPictureSource();

  @override
  ImageProvider picture(String file) => MemoryImage(_notAPicture);
}

/// The picture sits inside the item picture frame, which is light and has a border.
void _expectFramed(WidgetTester tester) {
  final frame = find.byKey(kItemPictureFrameKey);
  expect(frame, findsOneWidget, reason: 'the picture has its frame');
  expect(find.descendant(of: frame, matching: find.byType(RawImage)),
      findsOneWidget,
      reason: 'the picture is inside the frame');
  final box = tester.widget<Container>(frame).decoration! as BoxDecoration;
  expect(box.color!.computeLuminance(), greaterThan(0.8),
      reason: 'a light card, never black');
  expect(box.border, isNotNull, reason: 'a framed card');
}
