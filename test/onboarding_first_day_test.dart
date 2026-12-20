// The first practice step, the dots and done (plan 2026-12-11-onboarding, Task 16, End state
// 5, #321, #328). The first practice step explains the dots in one card: one dot is one right
// answer without help, one per format a day, and Learning ends when all fill. Start opens today's
// practice. When it closes, Done marks the onboarding document done and opens Today. The item
// page shows an "i" beside the dots line with the same text (#321). Today's first-run line says
// the pace (#328).
//
// Firestore is fake_cloud_firestore. The practice and Today are fakes of the step's seams.

import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart'
    show kTeachPerDay;
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/onboarding/first_day_step.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart'
    show SampleShelf;
import 'package:habit_craft/quiet_room/onboarding/goal_steps.dart'
    show kOnboardingStepFirstDay, kOnboardingStepTree;
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/progress_dots_info.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

/// The account's materials: onboarding reads none on this step.
class _NoMaterials implements MaterialsRemote {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('the first practice step adds no material');
}

/// An onboarding store whose save fails while [fail] is set.
class _Store extends OnboardingStore {
  _Store(FakeFirebaseFirestore firestore)
      : super(firestore: firestore, uid: 'u1');

  bool fail = false;

  @override
  Future<void> save(OnboardingState state) {
    if (fail) throw StateError('offline');
    return super.save(state);
  }
}

class _Harness {
  final firestore = FakeFirebaseFirestore();
  late final store = _Store(firestore);
  int lessonsOpened = 0;
  int todayOpened = 0;

  Future<Map<String, dynamic>?> doc() async =>
      (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();

  /// Today's practice: a route with Close, as the Review session is.
  Future<void> openLesson(BuildContext context) async {
    lessonsOpened++;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (route) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(route).pop(),
          child: const Text('close lesson'),
        ),
      ),
    ));
  }

  Widget widget() => OnboardingWidget(
        store: store,
        materials: _NoMaterials(),
        shelf: SampleShelf(
          readIndex: () => throw UnimplementedError(),
          readSample: (_, __) => throw UnimplementedError(),
        ),
        laterSteps: onboardingFirstDaySteps(
          openLesson: openLesson,
          openToday: (_) => todayOpened++,
        ),
      );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
      MaterialApp(home: KeyedSubtree(key: UniqueKey(), child: child)));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Every text on screen, joined.
String _screenText(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        t.data ?? t.textSpan?.toPlainText() ?? '',
    ].join('\n');

/// D4: no onboarding line names the writing systems or a test level.
final RegExp _notPlain =
    RegExp(r'kana|hiragana|katakana|jlpt|\bN[1-5]\b', caseSensitive: false);

const _atFirstDay = OnboardingState(
    step: kOnboardingStepFirstDay, material: 'starter', level: 'new');

/// A goal source with no goals.
class _NoGoals extends GoalSource {
  const _NoGoals();

  @override
  Future<GoalSnapshot> load() async => GoalSnapshot.empty;
}

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  setUpAll(holdHttpRequests);

  test(
      'the dots text says one dot per right answer without help, one per '
      'format a day, and that Learning ends when all fill', () {
    expect(kProgressDotsLines, [
      'One dot is one right answer without help.',
      'Each format fills at most one dot a day.',
      'Learning ends when all the dots fill.',
    ]);
  });

  test("Today's pace line says 2 new items a day and how to add more (#328)",
      () {
    expect(kTeachPerDay, 2);
    expect(kTodayPaceLine,
        contains('2 new items a day. Mark a lesson Studied to add its words'));
    expect(kTonightFirstLaunch, kTodayPaceLine);
  });

  testWidgets(
      'the first practice step explains the dots in one card and says the pace, '
      'in plain words', (tester) async {
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(tester, h.widget());

    expect(find.byKey(const ValueKey('onboarding-first-day')), findsOneWidget);
    final card = find.byKey(const ValueKey('progress-dots-card'));
    expect(card, findsOneWidget);
    for (final line in kProgressDotsLines) {
      expect(
          find.descendant(of: card, matching: find.text(line)), findsOneWidget);
    }
    expect(find.text(kTodayPaceLine), findsOneWidget);
    expect(find.text(kFirstDayStartLabel), findsOneWidget);
    expect(kFirstDayStartLabel, "Start today's practice",
        reason: 'the daily practice is never called a lesson');
    expect(find.text(kFirstDayDoneLabel), findsNothing,
        reason: 'Done waits for the practice');
    final text = _screenText(tester);
    expect(_notPlain.hasMatch(text), isFalse, reason: text);
  });

  testWidgets(
      'Start opens today\'s practice, and Done marks the document done and opens '
      'Today', (tester) async {
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kFirstDayStartLabel));
    expect(h.lessonsOpened, 1);
    expect(find.text('close lesson'), findsOneWidget);
    expect((await h.doc())!['done'], isFalse,
        reason: 'opening the practice does not end onboarding');

    await _tap(tester, find.text('close lesson'));
    expect(find.text(kFirstDayDoneLabel), findsOneWidget);
    expect(find.text(kFirstDayAfterLine), findsOneWidget);
    expect(kFirstDayAfterLine,
        'Your study is set up. Today shows your practice each day.');
    expect(h.todayOpened, 0);

    await _tap(tester, find.text(kFirstDayDoneLabel));
    final doc = (await h.doc())!;
    expect(doc['done'], isTrue);
    expect(doc['step'], kOnboardingStepFirstDay);
    expect(doc['material'], 'starter', reason: 'Done keeps the choices');
    expect(doc['level'], 'new');
    expect(h.todayOpened, 1);
    expect(await h.store.isOnboarded(), isTrue,
        reason: 'the start gate now opens Today');
  });

  testWidgets('a failed Done save keeps the step, opens no Today, and says why',
      (tester) async {
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(tester, h.widget());
    await _tap(tester, find.text(kFirstDayStartLabel));
    await _tap(tester, find.text('close lesson'));

    final capture = CaughtCapture();
    h.store.fail = true;
    await _tap(tester, find.text(kFirstDayDoneLabel));

    expect(capture.reasons, [kOnboardingSaveFailedReason]);
    expect(h.todayOpened, 0);
    expect((await h.doc())!['done'], isFalse);
    expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
    expect(find.text(kFirstDayDoneLabel), findsOneWidget);

    h.store.fail = false;
    await _tap(tester, find.text(kFirstDayDoneLabel));
    expect(h.todayOpened, 1);
    expect((await h.doc())!['done'], isTrue);
  });

  testWidgets('a practice that fails to open still offers Done',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(
      tester,
      OnboardingWidget(
        store: h.store,
        materials: _NoMaterials(),
        shelf: SampleShelf(
          readIndex: () => throw UnimplementedError(),
          readSample: (_, __) => throw UnimplementedError(),
        ),
        laterSteps: onboardingFirstDaySteps(
          openLesson: (_) async => throw StateError('no course'),
          openToday: (_) => h.todayOpened++,
        ),
      ),
    );

    await _tap(tester, find.text(kFirstDayStartLabel));
    expect(capture.reasons, [kFirstDayOpenFailedReason]);
    expect(find.text(kFirstDayDoneLabel), findsOneWidget);
    await _tap(tester, find.text(kFirstDayDoneLabel));
    expect(h.todayOpened, 1);
  });

  testWidgets('Back on the first practice step goes to the tree step',
      (tester) async {
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kOnboardingBackLabel));
    expect((await h.doc())!['step'], kOnboardingStepTree);
    expect((await h.doc())!['done'], isFalse);
  });

  testWidgets('a restart on the first practice step opens it again',
      (tester) async {
    final h = _Harness();
    await h.store.save(_atFirstDay);
    await _pump(tester, h.widget());
    await _pump(tester, h.widget());
    expect(find.byKey(const ValueKey('onboarding-first-day')), findsOneWidget);
  });

  testWidgets(
      'the item page shows an "i" beside the dots line that opens the same '
      'text (#321)', (tester) async {
    final semantics = tester.ensureSemantics();
    final catalog = ItemCatalog.fromDocs(
        _read('test/fixtures/course/jp_grammar.json'),
        _read('test/fixtures/course/jp_lessons.json'));
    final word = catalog.ofKind(ItemKind.word).first;
    tester.view.physicalSize = const Size(1000, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: ItemDetailWidget(
        itemId: word.id,
        store: JpStoreMemory(),
        catalog: catalog,
        clock: FixedClock(dayStart(300).add(const Duration(hours: 6))),
        goals: const _NoGoals(),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    final info = find.byKey(const ValueKey('progress-dots-info'));
    expect(info, findsOneWidget);
    expect(find.bySemanticsLabel(kProgressDotsTitle), findsOneWidget);
    // Beside the dots: on the row of the item tree's format pills (board LTItem, plan
    // 2026-12-16-sheet-upload-and-extraction, Task 11), to their right.
    final dots =
        tester.getRect(find.byKey(const ValueKey('item-tree-pills')).first);
    final i = tester.getRect(info);
    expect(i.left, greaterThanOrEqualTo(dots.right));
    expect(i.center.dy, closeTo(dots.center.dy, 24));
    expect(tester.getSize(info).height, greaterThanOrEqualTo(48));

    await tester.tap(info);
    await tester.pumpAndSettle();
    final dialog = find.byKey(const ValueKey('progress-dots-dialog'));
    expect(dialog, findsOneWidget);
    for (final line in kProgressDotsLines) {
      expect(find.descendant(of: dialog, matching: find.text(line)),
          findsOneWidget);
    }
    await tester.tap(find.text(kProgressDotsCloseLabel));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);

    // A screen reader can fire the "i": its node is a button with a tap action, and the
    // semantic tap opens the same dialog as a finger tap.
    final node = tester.getSemantics(find.bySemanticsLabel(kProgressDotsTitle));
    expect(node, containsSemantics(isButton: true, hasTapAction: true));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(dialog, findsOneWidget);
    await tester.tap(find.text(kProgressDotsCloseLabel));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    semantics.dispose();
  });

  testWidgets("Today's first-run line says the pace (#328)", (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: TonightCard(
            launch: Launch(decision: LaunchDecision.firstLaunch, day: 300)),
      ),
    ));
    await tester.pump();
    expect(find.text(kTodayPaceLine), findsOneWidget);
    expect(
        find.textContaining(
            '2 new items a day. Mark a lesson Studied to add its words'),
        findsOneWidget);
  });
}
