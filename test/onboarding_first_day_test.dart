// The first practice, the ticks and done (plan 2026-12-11-onboarding, Task 16, #321, #328;
// one-screen start, plan 2026-12-19-navigation-and-journeys, Task 13, D9, D10). The one
// onboarding question saves done ([onboardingDone]) and then opens today's practice
// ([runFirstPractice]). When the practice closes, Today opens. A practice that does not open
// still opens Today. A done account on the onboarding route sees Go to Today. The ticks text
// says one tick is one right answer without help, one per format a day, and that Learning ends
// when every format has all its ticks. The item page shows an "i" beside the ticks with that
// text (#321). Today's first-run line says the pace (#328).
//
// Firestore is fake_cloud_firestore. The practice and Today are fakes of the seams.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/first_day_step.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';
import 'package:habit_craft/quiet_room/progress_dots_info.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

class _Materials implements MaterialsRemote {
  final List<CourseMaterial> added = [];

  @override
  Future<List<CourseMaterial>> materials() async => [...added];

  @override
  Future<void> add(CourseMaterial material) async => added.add(material);

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError();
}

class _Harness {
  final firestore = FakeFirebaseFirestore();
  late final store = OnboardingStore(firestore: firestore, uid: 'u1');
  int practiceOpened = 0;
  int todayOpened = 0;

  Future<Map<String, dynamic>?> doc() async =>
      (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();

  /// Today's practice: a route with Close, as the Review session is.
  Future<void> openPractice(BuildContext context) async {
    practiceOpened++;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (route) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(route).pop(),
          child: const Text('close practice'),
        ),
      ),
    ));
  }

  Widget widget({OpenFirstPractice? open}) => OnboardingWidget(
        store: store,
        materials: _Materials(),
        shelf: SampleShelf(
          readIndex: () => throw UnimplementedError(),
          readSample: (_, __) => throw UnimplementedError(),
        ),
        onMaterialAdded: () {},
        openFirstPractice: open ?? openPractice,
        openToday: (_) => todayOpened++,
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
      'the ticks text says one tick per right answer without help, one per '
      'format a day, and that Learning ends when every format has its ticks',
      () {
    expect(kProgressDotsTitle, 'What the ticks mean');
    expect(kProgressDotsLines, [
      'One tick is one right answer without help.',
      'Each format earns at most one tick a day.',
      'Learning ends when every format has all its ticks.',
    ]);
  });

  test("Today's pace line says 2 new items a day and how to add more (#328)",
      () {
    expect(kTeachPerDay, 2);
    expect(kTodayPaceLine,
        contains('2 new items a day. Mark a lesson Studied to add its words'));
    expect(kTonightFirstLaunch, kTodayPaceLine);
  });

  test(
      'onboardingDone keeps the choices and marks the first practice step done',
      () {
    final done = onboardingDone(const OnboardingState(
        step: kOnboardingStepMaterial, material: 'sample', sampleId: 'cafe'));
    expect(done.step, kOnboardingStepFirstDay);
    expect(done.material, 'sample');
    expect(done.sampleId, 'cafe');
    expect(done.done, isTrue);
  });

  testWidgets(
      'the choice saves done before the practice opens, and Today opens when it '
      'closes', (tester) async {
    final h = _Harness();
    await _pump(tester, h.widget());

    await _tap(tester, find.text(kNewToJapaneseLabel));
    expect(h.practiceOpened, 1);
    expect(find.text('close practice'), findsOneWidget);
    expect((await h.doc())!['done'], isTrue,
        reason: 'a restart during the practice opens Today');
    expect(await h.store.isOnboarded(), isTrue);
    expect(h.todayOpened, 0);

    await _tap(tester, find.text('close practice'));
    expect(h.todayOpened, 1);
  });

  testWidgets('a practice that fails to open still opens Today',
      (tester) async {
    final capture = CaughtCapture();
    final h = _Harness();
    await _pump(
        tester, h.widget(open: (_) async => throw StateError('no course')));

    await _tap(tester, find.text(kNewToJapaneseLabel));
    expect(capture.reasons, [kFirstDayOpenFailedReason]);
    expect(kFirstDayOpenFailedReason, isNot(contains('lesson')),
        reason: 'the daily practice is never called a lesson');
    expect(h.todayOpened, 1);
  });

  testWidgets(
      'a done account on the onboarding route sees one line and Go to Today, in '
      'plain words', (tester) async {
    final h = _Harness();
    await h.store.save(const OnboardingState(
        step: kOnboardingStepFirstDay, material: 'starter', done: true));
    await _pump(tester, h.widget());

    expect(find.byKey(const ValueKey('onboarding-first-day')), findsOneWidget);
    expect(find.text(kFirstDayAfterLine), findsOneWidget);
    expect(kFirstDayAfterLine,
        'Your study is set up. Today shows your practice each day.');
    final text = _screenText(tester);
    expect(_notPlain.hasMatch(text), isFalse, reason: text);
    expect(text.toLowerCase(), isNot(contains('lesson')), reason: text);

    await _tap(tester, find.text(kFirstDayTodayLabel));
    expect(h.todayOpened, 1);
    expect(h.practiceOpened, 0);
  });

  testWidgets(
      'the item page shows an "i" beside the ticks line that opens the same '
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
    // Beside the ticks: on the row of the item tree's format pills (board LTItem, plan
    // 2026-12-16-sheet-upload-and-extraction, Task 11), to their right.
    final pills =
        tester.getRect(find.byKey(const ValueKey('item-tree-pills')).first);
    final i = tester.getRect(info);
    expect(i.left, greaterThanOrEqualTo(pills.right));
    expect(i.center.dy, closeTo(pills.center.dy, 24));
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

  testWidgets('the ticks card shows the title, an example row and the text',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(child: ProgressDotsInfoCard()))));
    final card = find.byKey(const ValueKey('progress-dots-card'));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.text(kProgressDotsTitle)),
        findsOneWidget);
    for (final line in kProgressDotsLines) {
      expect(
          find.descendant(of: card, matching: find.text(line)), findsOneWidget);
    }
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
