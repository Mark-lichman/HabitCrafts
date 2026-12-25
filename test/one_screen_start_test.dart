// The one-screen start, ticks, and How your tree grows (plan
// 2026-12-19-navigation-and-journeys, Task 13, D9, D10, D16, End state 9).
//
// After sign-up, onboarding asks only What will you study?. One choice adds the material, marks
// the onboarding document done and opens the first practice session. When the practice
// closes, Today opens. No welcome, level, goal, habit or tree step comes first or after (D9).
// Every learner string says ticks, not dots (D10). The "How your tree grows" page has its own
// route and names each stage as `stageName()` does (D16).
//
// Firestore is fake_cloud_firestore. The practice and Today are fakes of the screen's seams.

import 'dart:io';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/backend/push_notifications/push_notifications_handler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, kFormatCreditsNeeded;
import 'package:habit_craft/flutter_flow/nav/nav.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show stageName;
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/onboarding/first_day_step.dart';
import 'package:habit_craft/quiet_room/onboarding/material_step.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart';
import 'package:habit_craft/quiet_room/progress_dots_info.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;
import 'package:habit_craft/quiet_room/tree/tree_guide_page.dart';

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

/// The account's materials, kept in memory.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> added = [];

  @override
  Future<List<CourseMaterial>> materials() async => [...added];

  @override
  Future<void> add(CourseMaterial material) async {
    added.removeWhere((m) => m.id == material.id);
    added.add(material);
  }

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) =>
      throw UnimplementedError('no sample on this path');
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
  final materials = _Materials();
  int practiceOpened = 0;
  int todayOpened = 0;

  /// Whether the onboarding document said done when the practice opened.
  bool? doneAtOpen;

  Future<Map<String, dynamic>?> doc() async =>
      (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();

  /// Today's practice: a route with Close, as the Review session is.
  Future<void> openPractice(BuildContext context) async {
    practiceOpened++;
    doneAtOpen = (await doc())?['done'] == true;
    if (!context.mounted) return;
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
        materials: materials,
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

class _User extends BaseAuthUser {
  _User(this.id);

  final String id;

  @override
  bool get loggedIn => true;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: id);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String password) => null;
  @override
  Future? sendEmailVerification() => null;
}

/// A quoted string literal on one line of Dart source.
final RegExp _literal = RegExp(r"'([^'\n]*)'" '|' r'"([^"\n]*)"');

/// A literal that is a key or an id, such as `progress-dots-card`: never shown to a learner.
final RegExp _keyLike = RegExp(r'^[a-z0-9_-]+$');

/// The word dot or dots, alone.
final RegExp _dotWord = RegExp(r'\bdots?\b', caseSensitive: false);

void main() {
  setUpAll(holdHttpRequests);

  group('the one-screen start (D9)', () {
    testWidgets('a new account opens on What will you study? and nothing else',
        (tester) async {
      final h = _Harness();
      await _pump(tester, h.widget());

      expect(find.byKey(const ValueKey('onboarding-material')), findsOneWidget);
      expect(find.text('What will you study?'), findsOneWidget);
      expect(find.text(kNewToJapaneseLabel), findsOneWidget);
      for (final gone in [
        'Welcome',
        'Begin',
        'Where are you starting?',
        'Your big goal',
        'Your habit',
        'Your tree',
        'Back',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(await h.doc(), isNull, reason: 'opening saves nothing');
    });

    testWidgets(
        'one choice adds the material, marks onboarding done and opens the first '
        'practice, and its close opens Today', (tester) async {
      final h = _Harness();
      await _pump(tester, h.widget());

      await _tap(tester, find.text(kNewToJapaneseLabel));

      expect(h.materials.added.single.kind, MaterialKind.starter);
      expect(h.practiceOpened, 1, reason: 'one tap past sign-up');
      expect(h.doneAtOpen, isTrue,
          reason: 'a restart mid-practice opens Today, not onboarding');
      expect(find.text('close practice'), findsOneWidget);
      final doc = (await h.doc())!;
      expect(doc['done'], isTrue);
      expect(doc['step'], kOnboardingStepFirstDay);
      expect(doc['material'], 'starter');
      expect(doc.containsKey('level'), isFalse, reason: 'no level step');
      expect(await h.store.isOnboarded(), isTrue);
      expect(h.todayOpened, 0, reason: 'Today waits for the practice');

      await _tap(tester, find.text('close practice'));
      expect(h.todayOpened, 1);
      for (final gone in ['Your big goal', 'Your habit', 'Your tree']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets(
        'a failed save keeps the choice, opens no practice, and says why',
        (tester) async {
      final capture = CaughtCapture();
      final h = _Harness();
      h.store.fail = true;
      await _pump(tester, h.widget());

      await _tap(tester, find.text(kNewToJapaneseLabel));
      expect(capture.reasons, contains(kOnboardingSaveFailedReason));
      expect(find.text(kOnboardingSaveFailedLine), findsOneWidget);
      expect(h.practiceOpened, 0);
      expect(h.todayOpened, 0);
      expect(find.text(kNewToJapaneseLabel), findsOneWidget);

      h.store.fail = false;
      await _tap(tester, find.text(kNewToJapaneseLabel));
      expect(h.practiceOpened, 1);
      expect((await h.doc())!['done'], isTrue);
    });

    testWidgets('a practice that fails to open still opens Today',
        (tester) async {
      final capture = CaughtCapture();
      final h = _Harness();
      await _pump(
          tester, h.widget(open: (_) async => throw StateError('no course')));

      await _tap(tester, find.text(kNewToJapaneseLabel));
      expect(capture.reasons, [kFirstDayOpenFailedReason]);
      expect(h.todayOpened, 1);
      expect((await h.doc())!['done'], isTrue);
    });

    testWidgets(
        'a done account that opens onboarding sees Go to Today, which opens it',
        (tester) async {
      final h = _Harness();
      await h.store.save(const OnboardingState(
          step: kOnboardingStepFirstDay, material: 'starter', done: true));
      await _pump(tester, h.widget());

      expect(find.text(kFirstDayAfterLine), findsOneWidget);
      expect(find.text(kNewToJapaneseLabel), findsNothing);
      await _tap(tester, find.text(kFirstDayTodayLabel));
      expect(h.todayOpened, 1);
      expect(h.practiceOpened, 0);
    });

    testWidgets('a step an older build saved opens the one question',
        (tester) async {
      final h = _Harness();
      for (final old in ['welcome', 'level', 'northStar', 'habit', 'tree']) {
        await h.store.save(OnboardingState(step: old));
        await _pump(tester, h.widget());
        expect(
            find.byKey(const ValueKey('onboarding-material')), findsOneWidget,
            reason: old);
      }
    });
  });

  group('ticks, not dots (D10)', () {
    test('the progress text says ticks', () {
      expect(kProgressDotsTitle, 'What the ticks mean');
      for (final line in [kProgressDotsTitle, ...kProgressDotsLines]) {
        expect(_dotWord.hasMatch(line), isFalse, reason: line);
        expect(line.toLowerCase(), isNot(contains('dot')), reason: line);
      }
      expect(kProgressDotsLines.join(' '), contains('tick'));
    });

    test('no string literal under lib/ says dot or dots', () {
      final hits = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = lines[i].trimLeft();
          if (code.startsWith('//')) continue;
          for (final m in _literal.allMatches(lines[i])) {
            final text = m.group(1) ?? m.group(2) ?? '';
            if (_keyLike.hasMatch(text)) continue;
            if (_dotWord.hasMatch(text)) hits.add('${f.path}:${i + 1}: $text');
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    testWidgets('the first practice screens show no dots line', (tester) async {
      final h = _Harness();
      await _pump(tester, h.widget());
      expect(_dotWord.hasMatch(_screenText(tester)), isFalse);
      await h.store.save(const OnboardingState(
          step: kOnboardingStepFirstDay, material: 'starter', done: true));
      await _pump(tester, h.widget());
      expect(_dotWord.hasMatch(_screenText(tester)), isFalse);
    });
  });

  group('How your tree grows (D16)', () {
    testWidgets(
        'names each stage as stageName does, and the words you will see',
        (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: TreeGuidePage()));
      await tester.pumpAndSettle();

      expect(find.text(kTreeGuideTitle), findsOneWidget);
      expect(kTreeGuideTitle, 'How your tree grows');
      for (final stage in ItemStage.values) {
        expect(find.byKey(ValueKey('tree-guide-stage-${stage.name}')),
            findsOneWidget,
            reason: stage.name);
        expect(find.textContaining(stageName(stage)), findsWidgets,
            reason: stage.name);
      }
      for (final term in ['Water', 'Plant', 'Tick', 'Surprise check']) {
        expect(find.text(term), findsOneWidget, reason: term);
      }
      final text = _screenText(tester);
      // The tick need comes from the mastery rule, so the page cannot drift from it.
      expect(
          text,
          contains('Pick needs ${kFormatCreditsNeeded[AttemptFormat.pick]} '
              'tick'));
      expect(_dotWord.hasMatch(text), isFalse, reason: text);
    });

    test('the seed and leaves lines hold for any material', () {
      // learning_tree.dart makes any item with no state a seed, starter and sample items too,
      // and gives an item one leaf per format it has.
      expect(treeGuideStageLine(ItemStage.seed),
          'You have not met it yet. A lesson plants it.');
      expect(treeGuideStageLine(ItemStage.seed), isNot(contains('sheet')));
      final leaves = treeGuideStageLine(ItemStage.leaves);
      expect(leaves, startsWith('You met it. Each format it has, '));
      expect(leaves,
          endsWith(' is one leaf. Right answers fill them with ticks.'));
    });

    testWidgets('its route builds the page', (tester) async {
      final app = AppStateNotifier.instance;
      app.user = _User('u1');
      app.showSplashImage = false;
      addTearDown(() {
        app.user = null;
        app.showSplashImage = true;
      });
      final router = createRouter(app);
      addTearDown(router.dispose);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(TreeGuidePage.routePath, '/quietRoomTreeGuide');
      final list = router.configuration.findMatch(TreeGuidePage.routePath);
      expect(list.error, isNull, reason: 'the guide route is registered');
      final m = list.matches.single;
      expect((m.route as GoRoute).name, TreeGuidePage.routeName);
      final state = router.routerDelegate.builder.buildState(list, m);
      final context = tester.element(find.byType(SizedBox));
      final page = (m.route as GoRoute).pageBuilder!(context, state);
      final child = page is MaterialPage
          ? page.child
          : (page as CustomTransitionPage).child;
      expect((child as PushNotificationsHandler).child, isA<TreeGuidePage>());
    });

    testWidgets('openTreeGuide opens the page, and Back returns',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openTreeGuide(context),
              child: const Text('open guide'),
            ),
          ),
        ),
      ));
      await _tap(tester, find.text('open guide'));
      expect(find.byType(TreeGuidePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('open guide'), findsOneWidget);
    });
  });
}
