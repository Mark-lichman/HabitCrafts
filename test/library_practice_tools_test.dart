// Library's Practice tools (plan 2026-12-19-navigation-and-journeys, Task 10, PIN-4, PIN-13).
//
// Today loses its quiet links (Task 9), so the three drills and the Discuss with Mari list
// open from a Practice tools section on Library's first view: the Library tab, then the
// tool, two taps from Today (ranks 10 and 15). The section is part of the Lessons view, the
// Library's first view since its tree view retired (plan 2026-12-26, Task 3.1), so the other
// chips do not carry it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';

import 'jp_screen_harness.dart';
import 'library_tree_test.dart' show preloadCourse, settle;

/// Pumps the Library under a router that knows the tools' routes, and returns the list each
/// route appends its name (and drill mode) to. [size] is the screen in logical pixels.
Future<List<String>> pumpLibrary(WidgetTester tester,
    {Size size = const Size(1200, 12000)}) async {
  final pushed = <String>[];
  GoRoute stub(String name, String path) => GoRoute(
        name: name,
        path: path,
        builder: (_, state) {
          final mode = state.uri.queryParameters['mode'];
          pushed.add(mode == null ? name : '$name:$mode');
          return Text('opened $name');
        },
      );
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => QuietRoomLibraryWidget(
          articles: Stream<List<ArticlesRecord>>.value(const [])),
    ),
    stub(DiscussListWidget.routeName, DiscussListWidget.routePath),
    stub(QuietRoomDrillsWidget.routeName, QuietRoomDrillsWidget.routePath),
  ]);
  addTearDown(router.dispose);
  await preloadCourse(tester);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router),
      size: size);
  await settle(tester);
  return pushed;
}

/// The tool button labeled [label] inside the Practice tools section.
Finder tool(String label) => find.descendant(
    of: find.byKey(kLibraryPracticeToolsKey),
    matching: find.widgetWithText(InkWell, label));

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'Library\'s first view shows Practice tools with the three drills and '
      'Discuss with Mari', (tester) async {
    await pumpLibrary(tester);

    final section = find.byKey(kLibraryPracticeToolsKey);
    expect(section, findsOneWidget,
        reason: 'the section is on the view the Library opens on');
    expect(find.byType(LibraryLessonsView), findsOneWidget);
    expect(
        find.descendant(
            of: section, matching: find.text(kLibraryPracticeToolsTitle)),
        findsOneWidget);
    for (final label in [
      'Conjugation',
      'Verb pairs',
      'Numbers and counters',
      kDiscussWithMari,
    ]) {
      expect(tool(label), findsOneWidget, reason: '$label is a Practice tool');
    }
    expect(
        kLibraryPracticeTools.map((p) => p.label),
        [
          'Conjugation',
          'Verb pairs',
          'Numbers and counters',
          kDiscussWithMari,
        ],
        reason: 'the three drills, then the Discuss list');
  });

  testWidgets('Practice tools sit above the lessons, under the chips',
      (tester) async {
    await pumpLibrary(tester);
    final section = tester.getRect(find.byKey(kLibraryPracticeToolsKey));
    final chips = tester.getRect(find.byKey(kLibraryLessonsTabKey));
    final tree = tester.getRect(find.byType(LibraryLessonsView));
    expect(section.top, greaterThan(chips.bottom));
    expect(tree.top, greaterThanOrEqualTo(section.bottom));
  });

  testWidgets('Discuss with Mari opens the Discuss list in one tap',
      (tester) async {
    final pushed = await pumpLibrary(tester);
    await tester.tap(tool(kDiscussWithMari));
    await tester.pumpAndSettle();
    expect(pushed, [DiscussListWidget.routeName]);
    expect(find.text('opened ${DiscussListWidget.routeName}'), findsOneWidget);
  });

  for (final (label, mode) in [
    ('Conjugation', 'conjugation'),
    ('Verb pairs', 'pairs'),
    ('Numbers and counters', 'reference'),
  ]) {
    testWidgets('$label opens its drill in one tap', (tester) async {
      final pushed = await pumpLibrary(tester);
      await tester.tap(tool(label));
      await tester.pumpAndSettle();
      expect(pushed, ['${QuietRoomDrillsWidget.routeName}:$mode']);
    });
  }

  testWidgets('a drill that returns leaves Practice tools on the Library',
      (tester) async {
    await pumpLibrary(tester);
    final keyBefore =
        tester.widget<LibraryLessonsView>(find.byType(LibraryLessonsView)).key;
    await tester.tap(tool('Conjugation'));
    await tester.pumpAndSettle();
    final context =
        tester.element(find.text('opened ${QuietRoomDrillsWidget.routeName}'));
    GoRouter.of(context).pop();
    await settle(tester);
    expect(find.byKey(kLibraryPracticeToolsKey), findsOneWidget);
    expect(find.byType(LibraryLessonsView), findsOneWidget);
    expect(
        tester.widget<LibraryLessonsView>(find.byType(LibraryLessonsView)).key,
        isNot(equals(keyBefore)),
        reason: 'the Lessons view reads the record again when a tool returns');
  });

  testWidgets('the other chips do not carry Practice tools', (tester) async {
    await pumpLibrary(tester);
    for (final chip in [
      LibraryChip.search,
      LibraryChip.resources,
    ]) {
      await tester.tap(find.byKey(libraryChipKey(chip)));
      await settle(tester);
      expect(find.byKey(kLibraryPracticeToolsKey), findsNothing,
          reason: '${libraryChipLabel(chip)} is not the first view');
    }
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);
    expect(find.byKey(kLibraryPracticeToolsKey), findsOneWidget);
  });

  // A short landscape phone at a large text scale: the section must not overflow, and the
  // lessons keep room to show. The scale is 1.5 because the shared bottom bar
  // (quiet_room_nav_bar.dart) overflows at 2.0 on any 360 high screen, with or without
  // this section.
  testWidgets('Practice tools fit a short screen at a large text scale',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpLibrary(tester, size: const Size(640, 360));
    expect(tester.takeException(), isNull);
    expect(find.byKey(kLibraryPracticeToolsKey), findsOneWidget);
    final treeHeight = tester.getSize(find.byType(LibraryLessonsView)).height;
    expect(treeHeight, greaterThan(0));
    final shown = tester.getRect(find.ancestor(
        of: find.byKey(kLibraryPracticeToolsKey),
        matching: find.byType(SingleChildScrollView)));
    // The section and the lessons fill the box under the chips, so their sum is
    // the height the cap is a share of.
    expect(
        shown.height,
        lessThanOrEqualTo(
            (shown.height + treeHeight) * kLibraryPracticeToolsMaxShare + 0.01),
        reason: 'the section keeps to its share of the space under the chips');
  });
}
