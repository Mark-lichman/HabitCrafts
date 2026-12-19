// The session layout and the live tree panel (plan 2026-12-16-lessons-and-learning-tree,
// Task 9, End state 6, D12, PIN-12).
//
// At the breakpoint and up, the tree panel sits beside the phone-width session and updates
// after each answer: the item's leaf fills, the gain shows and the "now" mark sits on the
// try's item and leaf. The test reads `kWideLayoutBreakpoint` and covers 1000 px and 1280 px.
// Below the breakpoint, the panel is hidden and the tree button opens it as a sheet. Both the
// lesson session (`LessonSessionScreen`) and daily practice (`SessionWidget`) use the layout.
// A width change in the middle of a session moves the session and keeps its state.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrStudyScaffold;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart'
    show Launch, LaunchDecision;
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show seedFromLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show openExtraPractice;
import 'package:habit_craft/flutter_flow/quiet_room.dart' show QuietRoomMetrics;
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show kSecondsPerTry;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart'
    show LessonSessionWidget;
import 'package:habit_craft/quiet_room/progress_marks.dart' show FormatTickDots;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/session_layout.dart';
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

class _Item implements ItemDefLike {
  const _Item(this.id, this.formats);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 2;
  @override
  bool get hasProductionProbe => true;
  @override
  int get probeCount => 2;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  final Set<AttemptFormat> formats;
}

const _cat = _Item('w1', {AttemptFormat.pick, AttemptFormat.hear});
const _dog = _Item('w2', {AttemptFormat.pick, AttemptFormat.hear});

ItemDefLike? _lookup(String id) => switch (id) {
      'w1' => _cat,
      'w2' => _dog,
      _ => null,
    };

const _w1 = LessonItem(
    id: 'w1', kind: LessonItemKind.word, label: 'ねこ', kana: 'ねこ', en: 'cat');
const _w2 = LessonItem(
    id: 'w2', kind: LessonItemKind.word, label: 'いぬ', kana: 'いぬ', en: 'dog');

const _newCard = LessonTry(
  kind: TryKind.newCard,
  itemId: 'w1',
  format: null,
  prompt: 'ねこ',
  answer: 'ねこ',
  en: 'cat',
);
const _pickCat = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w1',
  format: AttemptFormat.pick,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
  choiceMode: ChoiceMode.english,
);
const _pickDog = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w2',
  format: AttemptFormat.pick,
  prompt: 'いぬ',
  answer: 'dog',
  choices: ['dog', 'cat'],
  choiceMode: ChoiceMode.english,
);

const _tries = [_newCard, _pickCat, _pickDog];

final _lesson = Lesson(
  sheetId: 'L01',
  number: 1,
  items: const [_w1, _w2],
  tries: _tries,
  minutes: _tries.length * kSecondsPerTry / 60,
);

final _sheet =
    LessonSheet(id: 'L01', number: 1, title: 'Test sheet', lessons: [_lesson]);

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

Future<void> _size(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<JpStore> _pumpLesson(WidgetTester tester, double width) async {
  await _size(tester, width);
  final store = JpStoreMemory(clock: () => _now);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonSessionScreen(
        lesson: _lesson,
        sheet: _sheet,
        store: store,
        lookup: _lookup,
        clock: FixedClock(_now),
        sessionId: 'layout-test',
        speak: (_) async => null,
        picture: (context, file) => Text('[$file]'),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return store;
}

/// Gives the surface a new [width] in the middle of a session, as a window resize does.
Future<void> _resize(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 1600);
  await tester.pumpAndSettle();
}

/// The key the lesson session gives the view of [t].
Key _tryKey(LessonTry t) => ValueKey('lesson-try ${t.key} ${t.round.name}');

/// A session stand-in. It counts how often its state is created and disposed, so a test
/// can tell a moved session from a rebuilt one without reading the layout.
class _CountedSession extends StatefulWidget {
  const _CountedSession(this.log);
  final List<String> log;
  @override
  State<_CountedSession> createState() => _CountedSessionState();
}

class _CountedSessionState extends State<_CountedSession> {
  @override
  void initState() {
    super.initState();
    widget.log.add('init');
  }

  @override
  void dispose() {
    widget.log.add('dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(key: ValueKey('counted-session'), height: 200);
}

/// A probe that holds typed text in its own state, as an answer field does.
class _TypingProbe extends StatefulWidget {
  const _TypingProbe();
  @override
  State<_TypingProbe> createState() => _TypingProbeState();
}

class _TypingProbeState extends State<_TypingProbe> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextField(key: const ValueKey('typing-probe'), controller: _text);
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

/// The ticks the panel draws on [itemId]'s leaf in [format], now or not.
int _leafTicks(WidgetTester tester, String itemId, AttemptFormat format) {
  final leaf = find.byWidgetPredicate((w) =>
      w.key == ValueKey('tree-leaf $itemId ${format.name}') ||
      w.key == ValueKey('tree-now-leaf $itemId ${format.name}'));
  expect(leaf, findsOneWidget, reason: 'the $format leaf of $itemId');
  return tester
      .widget<FormatTickDots>(
          find.descendant(of: leaf, matching: find.byType(FormatTickDots)))
      .ticks;
}

/// Expects the wide arm: the tree panel on screen, no tree button, and the panel's left
/// edge at or right of the session column's right edge.
void _expectPanelBeside(WidgetTester tester) {
  final panel = find.byKey(const ValueKey('tree-panel'));
  final column = find.byKey(const ValueKey('session-column'));
  expect(panel, findsOneWidget);
  expect(column, findsOneWidget);
  expect(find.byKey(const ValueKey('tree-button')), findsNothing);
  expect(tester.getTopLeft(panel).dx,
      greaterThanOrEqualTo(tester.getTopRight(column).dx));
}

double _pillFill(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('tree-panel-pill-fill')))
    .value!;

// --- daily practice ---------------------------------------------------------------------

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int _today = 300;

DateTime _at(int day) => dayStart(day).add(const Duration(hours: 6));

QueueEntry _entryOf(ItemDef i) => QueueEntry(
    itemId: i.id,
    kind: i.kind,
    section: PlanSection.practice,
    costSeconds: 10,
    wasDue: true,
    lesson: i.lesson);

/// A plan of [items], with [stretch] as the entries One more can add and [catchUp] as the
/// entries Catch up can add.
DayPlan _plan(List<ItemDef> items,
        {List<ItemDef> stretch = const [], List<ItemDef> catchUp = const []}) =>
    DayPlan(
      day: _today,
      builtAtUtc: _at(_today).toUtc(),
      entries: [for (final i in items) _entryOf(i)],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.none,
      stretchOffer: stretch.isNotEmpty,
      stretchEntries: [for (final i in stretch) _entryOf(i)],
      catchUpOffer: catchUp.isNotEmpty,
      catchUpEntries: [for (final i in catchUp) _entryOf(i)],
    );

/// A probe that shows its item and hands on a clear on its first scored probe.
Widget _clearProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  return TextButton(
    key: ValueKey('clear ${r.item.id}'),
    onPressed: () => r.onAnswer(DrillAnswer(
        itemId: r.item.id,
        probeId: probe.id,
        template: probe.template,
        production: probe.production,
        selfGraded: probe.selfGraded,
        grade: Grade.clear)),
    child: Text('probe ${r.item.id}'),
  );
}

Future<JpStoreMemory> _pumpPractice(
    WidgetTester tester, double width, DayPlan plan,
    {JpStoreMemory? seeded}) async {
  await _size(tester, width);
  final store = seeded ?? JpStoreMemory();
  await store.putDay(DayRecord(day: _today, plan: plan.encode(), position: 0));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        plan: plan,
        store: store,
        clock: FixedClock(_at(_today)),
        catalog: _catalog,
        probeBuilder: _clearProbe,
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
  return store;
}

/// A store whose first-launch seed ran today, so a launch resumes or plans, not seeds.
Future<JpStoreMemory> _seededStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = JpStoreMemory();
  await seedFromLessons(_today, store, _catalog, nowUtc: _at(_today).toUtc());
  return store;
}

/// Lets the store's futures and the course loads finish.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  setUpAll(holdHttpRequests);

  test(
      'the breakpoint sits in the 900 to 1100 px band, and 1000 and 1280 px are wide',
      () {
    expect(kWideLayoutBreakpoint, inInclusiveRange(900, 1100));
    expect(kWideLayoutBreakpoint, lessThanOrEqualTo(1000));
    expect(isWideLayout(1000), isTrue);
    expect(isWideLayout(1280), isTrue);
    expect(isWideLayout(kWideLayoutBreakpoint), isTrue);
    expect(isWideLayout(kWideLayoutBreakpoint - 1), isFalse);
  });

  for (final width in [1000.0, 1280.0]) {
    testWidgets(
        'at $width px the tree panel sits beside the phone-width lesson and grows after '
        'each answer', (tester) async {
      expect(width, greaterThanOrEqualTo(kWideLayoutBreakpoint));
      final store = await _pumpLesson(tester, width);

      // Beside, not under: the panel starts right of the session column.
      _expectPanelBeside(tester);
      final panel = find.byKey(const ValueKey('tree-panel'));
      final column = find.byKey(const ValueKey('session-column'));
      expect(tester.getSize(column).width, kSessionPhoneWidth);
      expect(tester.getSize(panel).width, lessThanOrEqualTo(kTreePanelWidth));

      // The pill, the items as seeds, the new card's item marked now with no leaf.
      expect(find.byKey(const ValueKey('tree-panel-pill')), findsOneWidget);
      expect(find.text('Test sheet · Lesson 1'), findsOneWidget);
      expect(_pillFill(tester), 0);
      expect(find.byKey(const ValueKey('tree-stage w1 seed')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w1')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w2')), findsNothing);
      expect(find.byKey(const ValueKey('tree-no-gains')), findsOneWidget);

      // The pick try: the now mark moves onto the pick leaf.
      await _tap(tester, const ValueKey('lesson-next'));
      expect(
          find.byKey(const ValueKey('tree-now-leaf w1 pick')), findsOneWidget);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 0);

      // A right answer fills the leaf, grows the stage, fills the pill and shows the gain.
      await _tap(tester, const ValueKey('choice cat'));
      final state = await tester.runAsync(() => store.mastery('w1'));
      expect(state, isNotNull);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick),
          itemGrowthOf('w1', state, _cat.formats).leaves.first.have);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 1);
      expect(
          find.byKey(const ValueKey('tree-stage w1 leaves')), findsOneWidget);
      expect(_pillFill(tester), greaterThan(0));
      expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);
      expect(
          (tester.widget<Text>(find.byKey(const ValueKey('tree-gain 0')))).data,
          startsWith('ねこ · '));

      // The next try moves the now mark to its item; a wrong answer grows nothing.
      await _tap(tester, const ValueKey('lesson-next'));
      expect(find.byKey(const ValueKey('tree-now w2')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w1')), findsNothing);
      expect(
          find.byKey(const ValueKey('tree-now-leaf w2 pick')), findsOneWidget);
      await _tap(tester, const ValueKey('choice cat'));
      expect(_leafTicks(tester, 'w2', AttemptFormat.pick), 0);
      expect(find.byKey(const ValueKey('tree-gain 1')), findsNothing);
    });
  }

  testWidgets(
      'below the breakpoint the panel is hidden, and the tree button opens it as a sheet '
      '(PIN-12)', (tester) async {
    await _pumpLesson(tester, 400);
    expect(isWideLayout(400), isFalse);
    expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
    expect(find.byKey(const ValueKey('tree-button')), findsOneWidget);
    expect(find.text(kTreeButtonLabel), findsOneWidget);

    // Answer the pick, then open the sheet: it shows the grown leaf and the gain.
    await _tap(tester, const ValueKey('lesson-next'));
    await _tap(tester, const ValueKey('choice cat'));
    await _tap(tester, const ValueKey('tree-button'));
    expect(find.byKey(const ValueKey('tree-panel')), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byKey(const ValueKey('tree-now-leaf w1 pick')), findsOneWidget);
    expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 1);
    expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);
  });

  testWidgets('just below the breakpoint the layout is the phone one',
      (tester) async {
    await _pumpLesson(tester, kWideLayoutBreakpoint - 1);
    expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
    expect(find.byKey(const ValueKey('tree-button')), findsOneWidget);
  });

  // A resize, a rotation or split screen moves the width over the breakpoint in the middle
  // of a session. The session must stay where it is: same try, same state object.
  for (final (from, to) in [(1280.0, 400.0), (400.0, 1280.0)]) {
    testWidgets(
        'a lesson keeps its try when the width goes from $from px to $to px and back',
        (tester) async {
      expect(isWideLayout(from), isNot(isWideLayout(to)));
      final store = await _pumpLesson(tester, from);
      final session = tester.state(find.byType(LessonSessionWidget));

      // Answer the pick: the lesson now stands on its answered pick try, not its new card.
      await _tap(tester, const ValueKey('lesson-next'));
      await _tap(tester, const ValueKey('choice cat'));
      expect(find.byKey(_tryKey(_pickCat)), findsOneWidget);

      for (final width in [to, from]) {
        await _resize(tester, width);
        expect(find.byKey(const ValueKey('tree-button')),
            isWideLayout(width) ? findsNothing : findsOneWidget,
            reason: 'the layout changed arm at $width px');
        expect(find.byKey(_tryKey(_pickCat)), findsOneWidget,
            reason: 'the answered pick try at $width px');
        expect(find.byKey(_tryKey(_newCard)), findsNothing,
            reason: 'the lesson did not restart at $width px');
        expect(tester.state(find.byType(LessonSessionWidget)), same(session),
            reason: 'the session state moved at $width px');
      }

      // The answer was scored once, and the lesson goes on to the try after it.
      final state = await tester.runAsync(() => store.mastery('w1'));
      expect(itemGrowthOf('w1', state, _cat.formats).leaves.first.have, 1);
      await _tap(tester, const ValueKey('lesson-next'));
      expect(find.byKey(_tryKey(_pickDog)), findsOneWidget);
    });
  }

  testWidgets(
      'the layout moves the session between its arms: beside the panel, under the button '
      'in a bounded height, under the button in an unbounded height',
      (tester) async {
    await _size(tester, 1280);
    final log = <String>[];
    final panel = TreePanelController(const TreePanelData());
    addTearDown(panel.dispose);
    late StateSetter setHost;
    var bounded = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(builder: (context, setState) {
          setHost = setState;
          return OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: bounded ? 800 : double.infinity,
            child: SessionLayout(panel: panel, session: _CountedSession(log)),
          );
        }),
      ),
    ));
    await tester.pumpAndSettle();
    expect(log, ['init']);

    Future<void> go(double width, {required bool isBounded}) async {
      setHost(() => bounded = isBounded);
      await _resize(tester, width);
      final wide = find.byKey(const ValueKey('session-layout-wide'));
      final narrow = find.byKey(const ValueKey('session-layout-narrow'));
      expect(wide, isWideLayout(width) ? findsOneWidget : findsNothing);
      expect(narrow, isWideLayout(width) ? findsNothing : findsOneWidget);
      final session = find.byKey(const ValueKey('counted-session'));
      expect(session, findsOneWidget);
      // The arm in use: only a bounded phone layout gives the session an Expanded.
      expect(find.ancestor(of: session, matching: find.byType(Expanded)),
          !isWideLayout(width) && isBounded ? findsOneWidget : findsNothing);
      expect(log, ['init'],
          reason: 'the session at $width px, bounded: $isBounded');
    }

    // Each arm, entered from each other arm.
    await go(400, isBounded: true);
    await go(400, isBounded: false);
    await go(1280, isBounded: false);
    await go(400, isBounded: false);
    await go(400, isBounded: true);
    await go(1280, isBounded: true);
    await go(kWideLayoutBreakpoint - 1, isBounded: true);
    await go(kWideLayoutBreakpoint, isBounded: true);

    await tester.pumpWidget(const SizedBox());
    expect(log, ['init', 'dispose']);
  });

  group('daily practice', () {
    final words = _catalog.ofKind(ItemKind.word);

    for (final (from, to) in [(1280.0, 400.0), (400.0, 1280.0)]) {
      testWidgets(
          'a practice card keeps its typed answer when the width goes from $from px to '
          '$to px and back', (tester) async {
        await _size(tester, from);
        final plan = _plan([words[0]]);
        final store = JpStoreMemory();
        await store
            .putDay(DayRecord(day: _today, plan: plan.encode(), position: 0));
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SessionWidget(
              plan: plan,
              store: store,
              clock: FixedClock(_at(_today)),
              catalog: _catalog,
              probeBuilder: (context, r) => const _TypingProbe(),
            ),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final field = find.byKey(const ValueKey('typing-probe'));
        await tester.enterText(field, 'ねこ');
        final card = tester.state(find.byType(_TypingProbe));

        for (final width in [to, from]) {
          await _resize(tester, width);
          expect(find.byKey(const ValueKey('tree-button')),
              isWideLayout(width) ? findsNothing : findsOneWidget,
              reason: 'the layout changed arm at $width px');
          expect(tester.widget<TextField>(field).controller!.text, 'ねこ',
              reason: 'the typed answer at $width px');
          expect(tester.state(find.byType(_TypingProbe)), same(card),
              reason: 'the card state moved at $width px');
        }
      });
    }

    for (final width in [1000.0, 1280.0]) {
      testWidgets(
          'at $width px the panel sits beside practice, marks the card now and grows '
          'after each answer', (tester) async {
        final plan = _plan([words[0], words[1]]);
        final store = await _pumpPractice(tester, width, plan);
        _expectPanelBeside(tester);
        // Practice spans many lessons, so it shows no lesson pill.
        expect(find.byKey(const ValueKey('tree-panel-pill')), findsNothing);
        for (final w in [words[0], words[1]]) {
          expect(find.byKey(ValueKey('tree-item ${w.id}')), findsOneWidget);
        }
        expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsOneWidget);

        final before = await tester.runAsync(() => store.mastery(words[0].id));
        await tester.tap(find.byKey(ValueKey('clear ${words[0].id}')));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final after = await tester.runAsync(() => store.mastery(words[0].id));
        final growth = itemGrowthOf(words[0].id, after, words[0].formats);
        for (final leaf in growth.leaves) {
          expect(_leafTicks(tester, words[0].id, leaf.format), leaf.have,
              reason: 'the ${leaf.format} leaf reads the stored state');
        }
        // The first clear moves the word: its leaves hold a tick and the gain shows.
        final progress = answerProgressOf(
            before ?? MasteryState.initial(words[0].id), after!);
        expect(progress, isNotNull);
        expect(growth.ticks, greaterThan(0));
        expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);

        await tester.tap(find.text('Next'));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        expect(find.byKey(ValueKey('tree-now ${words[1].id}')), findsOneWidget);
        expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsNothing);
      });
    }

    testWidgets(
        'on a phone practice shows the tree button, which opens the panel',
        (tester) async {
      await _pumpPractice(tester, 400, _plan([words[0]]));
      expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tree-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tree-panel')), findsOneWidget);
      expect(find.byKey(ValueKey('tree-item ${words[0].id}')), findsOneWidget);
      expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsOneWidget);
    });

    group('two words with one kana (PIN-18)', () {
      // The test course reads 橋 "bridge" (L32_06) and 箸 "chopsticks" (L33_06) both as
      // はし. The labels below are written out, not built with the app's label helper.
      final bridge = _catalog.byId('L32_06')!;
      final chopsticks = _catalog.byId('L33_06')!;
      // A word whose kana no other word of the plan has.
      final lone = words.firstWhere((w) => w.title != bridge.title);

      String rowLabel(WidgetTester tester, ItemDef item) {
        final texts = tester.widgetList<Text>(find.descendant(
            of: find.byKey(ValueKey('tree-item ${item.id}')),
            matching: find.byType(Text)));
        return texts.first.data!;
      }

      Future<void> clear(WidgetTester tester, ItemDef item) async {
        await tester.tap(find.byKey(ValueKey('clear ${item.id}')));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
      }

      testWidgets(
          'the panel labels each with its meaning, in its row and in its gain line',
          (tester) async {
        expect(bridge.title, 'はし');
        expect(chopsticks.title, 'はし');
        await _pumpPractice(tester, 1280, _plan([bridge, chopsticks, lone]));
        expect(rowLabel(tester, bridge), 'はし (bridge)');
        expect(rowLabel(tester, chopsticks), 'はし (chopsticks)');
        // A word with no partner keeps its plain kana.
        expect(rowLabel(tester, lone), lone.title);

        String gain() => tester
            .widget<Text>(find.byKey(const ValueKey('tree-gain 0')))
            .data!;
        await clear(tester, bridge);
        expect(gain(), startsWith('はし (bridge) · '));
        await tester.tap(find.text('Next'));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        await clear(tester, chopsticks);
        expect(gain(), startsWith('はし (chopsticks) · '));
        // The row a card rejoins the panel with keeps its label.
        expect(rowLabel(tester, bridge), 'はし (bridge)');
        expect(rowLabel(tester, chopsticks), 'はし (chopsticks)');
        await tester.tap(find.text('Next'));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        await clear(tester, lone);
        expect(gain(), startsWith('${lone.title} · '));
      });

      testWidgets('one of the pair alone keeps its plain kana', (tester) async {
        await _pumpPractice(tester, 1280, _plan([bridge, lone]));
        expect(rowLabel(tester, bridge), 'はし');
        await clear(tester, bridge);
        expect(
            tester.widget<Text>(find.byKey(const ValueKey('tree-gain 0'))).data,
            startsWith('はし · '));
      });

      for (final (name, plan) in [
        ('One more', _plan([bridge], stretch: [chopsticks])),
        ('Catch up', _plan([bridge], catchUp: [chopsticks])),
      ]) {
        testWidgets(
            'a word whose partner $name can add is labeled with its meaning '
            'from the start', (tester) async {
          await _pumpPractice(tester, 1280, plan);
          expect(rowLabel(tester, bridge), 'はし (bridge)');
        });
      }

      testWidgets('the end card lists each Mastered one with its meaning',
          (tester) async {
        // Each is Waiting with two right checks, so today's due answer is its last check.
        final store = JpStoreMemory();
        for (final w in [bridge, chopsticks]) {
          await store.putMastery(MasteryState(
            itemId: w.id,
            status: MasteryStatus.waiting,
            leftLearningOn: _today - 19,
            checks: 2,
            checkFrom: _today - 12,
            lastScoredDay: _today - 12,
          ));
        }
        await _pumpPractice(tester, 400, _plan([bridge, chopsticks]),
            seeded: store);
        for (final w in [bridge, chopsticks]) {
          await clear(tester, w);
          await tester.tap(find.text('Next'));
          for (var i = 0; i < 6; i++) {
            await tester.pump();
          }
        }
        expect(find.text('Mastered today'), findsOneWidget);
        expect(find.text('はし (bridge)'), findsOneWidget);
        expect(find.text('はし (chopsticks)'), findsOneWidget);
      });
    });

    // The app hosts practice inside QrStudyScaffold, whose content is capped at the
    // reading width unless the host lifts the cap. These cases pump the app's hosts, not a
    // bare Scaffold, so a host that drops its override fails here.
    testWidgets('at 1280 px the Review page lets the panel sit beside practice',
        (tester) async {
      await _size(tester, 1280);
      final store = await _seededStore();
      await store.putDay(DayRecord(
          day: _today,
          plan: _plan([words[0], words[1]]).encode(),
          position: 0));
      await tester.pumpWidget(MaterialApp(
        home: QuietRoomReviewPage(
            store: store, catalog: _catalog, clock: FixedClock(_at(_today))),
      ));
      await _settle(tester);
      expect(find.byType(SessionWidget), findsOneWidget);
      _expectPanelBeside(tester);
    });

    testWidgets('at 1280 px Extra practice lets the panel sit beside practice',
        (tester) async {
      await _size(tester, 1280);
      final store = await _seededStore();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-extra'),
              onPressed: () => openExtraPractice(context,
                  launch:
                      const Launch(decision: LaunchDecision.done, day: _today),
                  store: store,
                  catalog: _catalog,
                  clock: FixedClock(_at(_today))),
              child: const Text('Extra practice'),
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const ValueKey('open-extra')));
      await _settle(tester);
      expect(find.byType(SessionWidget), findsOneWidget);
      _expectPanelBeside(tester);
    });

    testWidgets(
        'at 1280 px QrStudyScaffold with its default width keeps the phone arm',
        (tester) async {
      await _size(tester, 1280);
      final panel = TreePanelController(const TreePanelData());
      addTearDown(panel.dispose);
      await tester.pumpWidget(MaterialApp(
        home: QrStudyScaffold(
          child:
              SessionLayout(panel: panel, session: const SizedBox(height: 200)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(QuietRoomMetrics.readMax, lessThan(kWideLayoutBreakpoint));
      expect(
          find.byKey(const ValueKey('session-layout-narrow')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
      expect(find.byKey(const ValueKey('tree-button')), findsOneWidget);
    });
  });

  // The app passes the system text scale through, so the stage track's label must fit
  // the panel's width at a large scale. Every stage is drawn: the petals one carries the
  // longest label, its check count.
  for (final scale in [1.0, 2.0]) {
    testWidgets(
        'at a ${scale}x text scale every stage track fits the panel width',
        (tester) async {
      await _size(tester, 400);
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
              size: const Size(400, 1600),
              textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: kTreePanelWidth,
                child: TreePanelWidget(
                  data: TreePanelData(items: [
                    for (final s in ItemStage.values)
                      TreePanelItem(
                        label: 'item ${s.name}',
                        growth: ItemGrowth(
                          itemId: s.name,
                          stage: s,
                          leaves: const [
                            TreeLeaf(
                                format: AttemptFormat.pick, have: 1, need: 3),
                            TreeLeaf(
                                format: AttemptFormat.hear, have: 0, need: 3),
                          ],
                          petals: s == ItemStage.petals ? 2 : 0,
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
          find.byKey(const ValueKey('tree-stage-name petals')), findsOneWidget);
    });
  }

  // Operator ruling (a), 2026-12-17: a plan with dozens of items keeps Newest gains and the
  // current item row in view. Newest gains sits above the item list, and the list scrolls the
  // current row into view on each try.
  group('a long plan', () {
    const count = 30;
    String id(int n) => 'w$n';
    final items = [
      for (var n = 1; n <= count; n++)
        LessonItem(
            id: id(n),
            kind: LessonItemKind.word,
            label: 'item $n',
            kana: 'item $n',
            en: 'en $n'),
    ];
    // A new card for each item but the last, then a pick on the last one.
    final tries = [
      for (var n = 1; n < count; n++)
        LessonTry(
            kind: TryKind.newCard,
            itemId: id(n),
            format: null,
            prompt: 'item $n',
            answer: 'item $n',
            en: 'en $n'),
      LessonTry(
          kind: TryKind.pickMeaning,
          itemId: id(count),
          format: AttemptFormat.pick,
          prompt: 'item $count',
          answer: 'en $count',
          choices: ['en $count', 'en 1'],
          choiceMode: ChoiceMode.english),
    ];
    final longLesson = Lesson(
        sheetId: 'L02',
        number: 1,
        items: items,
        tries: tries,
        minutes: tries.length * kSecondsPerTry / 60);
    ItemDefLike? lookup(String i) =>
        _Item(i, const {AttemptFormat.pick, AttemptFormat.hear});

    Future<void> pumpLong(WidgetTester tester, double width) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LessonSessionScreen(
            lesson: longLesson,
            store: JpStoreMemory(clock: () => _now),
            lookup: lookup,
            clock: FixedClock(_now),
            sessionId: 'long-plan-test',
            speak: (_) async => null,
            picture: (context, file) => Text('[$file]'),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    /// Advances the lesson to its last try and answers it right.
    Future<void> walkToTheEnd(WidgetTester tester) async {
      for (var n = 1; n < count; n++) {
        await _tap(tester, const ValueKey('lesson-next'));
      }
      await _tap(tester, const ValueKey('choice en $count'));
    }

    /// Expects [f] wholly inside [area] and on screen.
    void expectInside(WidgetTester tester, Finder f, Rect area, String what) {
      final r = tester.getRect(f);
      final screen = Offset.zero &
          (tester.view.physicalSize / tester.view.devicePixelRatio);
      expect(r.top, greaterThanOrEqualTo(area.top - 0.5), reason: what);
      expect(r.bottom, lessThanOrEqualTo(area.bottom + 0.5), reason: what);
      expect(r.bottom, lessThanOrEqualTo(screen.bottom + 0.5), reason: what);
    }

    /// Expects the current row inside the item list's viewport, and Newest gains with the
    /// newest gain inside the panel, above the list.
    void expectBothInView(WidgetTester tester) {
      expect(find.byKey(ValueKey('tree-now ${id(count)}')), findsOneWidget);
      final panel = tester.getRect(find.byKey(const ValueKey('tree-panel')));
      final list = tester.getRect(find.byKey(const ValueKey('tree-items')));
      expect(list.height, lessThan(count * 40.0),
          reason: 'the list is shorter than its rows, so it must scroll');
      expectInside(tester, find.byKey(ValueKey('tree-item ${id(count)}')), list,
          'the current row');
      final heading = find.descendant(
          of: find.byKey(const ValueKey('tree-panel')),
          matching: find.text(kNewestGains));
      expectInside(tester, heading, panel, 'Newest gains');
      expectInside(tester, find.byKey(const ValueKey('tree-gain 0')), panel,
          'the newest gain');
      expect(tester.getRect(heading).bottom, lessThanOrEqualTo(list.top),
          reason: 'Newest gains sits above the item list');
    }

    testWidgets(
        'at 1280 px the panel keeps the current row and Newest gains in view far down '
        'the list', (tester) async {
      await pumpLong(tester, 1280);
      _expectPanelBeside(tester);
      await walkToTheEnd(tester);
      expectBothInView(tester);
    });

    testWidgets(
        'on a phone the sheet opens with the current row and Newest gains in view',
        (tester) async {
      await pumpLong(tester, 400);
      await walkToTheEnd(tester);
      await _tap(tester, const ValueKey('tree-button'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expectBothInView(tester);
    });

    /// The long lesson's panel data with the pill, three gains and [now] as the current row.
    TreePanelData longPanel(String now) =>
        lessonPanelData(longLesson, lookup: lookup).copyWith(
          nowItemId: now,
          gains: [
            for (var n = 1; n <= kTreePanelGains; n++)
              TreePanelGain(
                  label: 'item $n', progress: AnswerProgress.check(n)),
          ],
        );

    // A landscape phone gives the sheet little height, and a large text scale grows the
    // header past it. The header must yield, not overflow or push the list out of view.
    for (final scale in [1.0, 1.5]) {
      testWidgets(
          'on a short sheet at a ${scale}x text scale the header yields to the list',
          (tester) async {
        tester.view.physicalSize = const Size(400, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final panel = TreePanelController(longPanel(id(count)));
        addTearDown(panel.dispose);
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SessionLayout(
                panel: panel, session: const SizedBox(height: 100)),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tree-button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(BottomSheet), findsOneWidget);
        final list = tester.getRect(find.byKey(const ValueKey('tree-items')));
        expectInside(tester, find.byKey(ValueKey('tree-item ${id(count)}')),
            list, 'the current row');
      });
    }

    // A misses round can return to an item far above the current row, so the list must
    // scroll back up to it too.
    testWidgets(
        'the list scrolls back up when the current row moves to the top',
        (tester) async {
      await _size(tester, 400);
      final panel = TreePanelController(longPanel(id(count)));
      addTearDown(panel.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
                width: kTreePanelWidth,
                height: 500,
                child: LiveTreePanel(panel: panel)),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      var list = tester.getRect(find.byKey(const ValueKey('tree-items')));
      expectInside(tester, find.byKey(ValueKey('tree-item ${id(count)}')), list,
          'the last row');
      expect(tester.getRect(find.byKey(ValueKey('tree-item ${id(1)}'))).top,
          lessThan(list.top),
          reason: 'the first row starts scrolled out above the list');
      panel.setNow(id(1), null);
      await tester.pumpAndSettle();
      list = tester.getRect(find.byKey(const ValueKey('tree-items')));
      expectInside(tester, find.byKey(ValueKey('tree-item ${id(1)}')), list,
          'the first row');
    });

    // A sheet can list one word twice, so a lesson can carry two rows with one item id.
    // The panel must draw both rows with no duplicate-key error, with or without a now row.
    for (final now in [id(1), null]) {
      testWidgets('two rows with one item id draw with now = $now',
          (tester) async {
        await _size(tester, 400);
        final growth = ItemGrowth(
          itemId: id(1),
          stage: ItemStage.seed,
          leaves: const [
            TreeLeaf(format: AttemptFormat.pick, have: 0, need: 3),
          ],
          petals: 0,
        );
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: kTreePanelWidth,
                height: 500,
                child: TreePanelWidget(
                  data: TreePanelData(
                    items: [
                      TreePanelItem(label: 'item 1', growth: growth),
                      TreePanelItem(label: 'item 1 again', growth: growth),
                    ],
                    nowItemId: now,
                  ),
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(ValueKey('tree-item ${id(1)}')), findsNWidgets(2));
        expect(find.byKey(ValueKey('tree-now ${id(1)}')),
            now == null ? findsNothing : findsOneWidget,
            reason: 'only the first row with the current id is the now row');
      });
    }
  });

  test('the panel keeps the newest gains first, at most kTreePanelGains', () {
    final c = TreePanelController(const TreePanelData());
    for (var i = 1; i <= kTreePanelGains + 1; i++) {
      c.addGain(
          TreePanelGain(label: 'item $i', progress: AnswerProgress.check(i)));
    }
    expect(c.value.gains.length, kTreePanelGains);
    expect(c.value.gains.first.label, 'item ${kTreePanelGains + 1}');
    c.dispose();
  });
}
