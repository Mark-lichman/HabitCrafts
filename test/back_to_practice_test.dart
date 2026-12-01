// "Back to practice" and the lesson screen's back arrow when no screen is below (#266).
//
// A lesson screen loaded directly (a web reload or a link) is the only route, so a pop has
// nothing to return to. Back to practice then goes to the practice route, and the back arrow
// goes to the Japanese home (`/`). With a screen below, both still pop.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;

import 'jp_screen_harness.dart' show holdHttpRequests;

const String _lessonPath = '/lesson';

GoRouter _router({String initial = _lessonPath}) => GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/',
          builder: (context, __) => Scaffold(
            body: Column(children: [
              const Text('the Japanese home'),
              TextButton(
                onPressed: () => context.push('$_lessonPath?from=$kFromCard'),
                child: const Text('open the lesson'),
              ),
            ]),
          ),
        ),
        GoRoute(
          name: QuietRoomReviewPage.routeName,
          path: QuietRoomReviewPage.routePath,
          builder: (_, __) => const Scaffold(body: Text('the practice')),
        ),
        GoRoute(
          path: _lessonPath,
          builder: (_, state) => QrStudyScaffold(
            fromCard: state.uri.queryParameters['from'] == kFromCard,
            child: const Text('the lesson'),
          ),
        ),
      ],
    );

Future<void> _pump(WidgetTester tester, GoRouter router) async {
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'a from=card screen pushed as the only route returns to Practice on tap',
      (tester) async {
    final router = _router(initial: '$_lessonPath?from=$kFromCard');
    await _pump(tester, router);
    expect(find.text('the lesson'), findsOneWidget);

    await tester.tap(find.text(kBackToPractice));
    await tester.pumpAndSettle();
    expect(find.text('the lesson'), findsNothing);
    expect(find.text('the practice'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path,
        QuietRoomReviewPage.routePath);
  });

  testWidgets('the back arrow on the only route goes to the Japanese home',
      (tester) async {
    final router = _router(initial: '$_lessonPath?from=$kFromCard');
    await _pump(tester, router);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('the lesson'), findsNothing);
    expect(find.text('the Japanese home'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/');
  });

  testWidgets('with a screen below, Back to practice still pops to it',
      (tester) async {
    final router = _router(initial: '/');
    await _pump(tester, router);
    await tester.tap(find.text('open the lesson'));
    await tester.pumpAndSettle();
    expect(find.text('the lesson'), findsOneWidget);

    await tester.tap(find.text(kBackToPractice));
    await tester.pumpAndSettle();
    expect(find.text('the lesson'), findsNothing);
    expect(find.text('the practice'), findsNothing);
    expect(find.text('the Japanese home'), findsOneWidget);
  });

  testWidgets('with a screen below, the back arrow still pops to it',
      (tester) async {
    final router = _router(initial: '/');
    await _pump(tester, router);
    await tester.tap(find.text('open the lesson'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('the lesson'), findsNothing);
    expect(find.text('the Japanese home'), findsOneWidget);
  });
}
