// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Welcome back card (plan 2026-11-02, Task 20, D9, PIN-9; plan 2026-11-30, Task 6; plan
// 2026-12-19-navigation-and-journeys, Task 3, D3, PIN-3). After two or more missed local days,
// `onLaunch` builds the Welcome back plan (the daily practice with New paused), and Today's
// Daily practice card shows this card in place of the Tonight card ([TonightPanel],
// tonight_card.dart): the days away, the items in today's practice, New paused for today, and
// one loud Start. It has no
// route of its own: it is a card on Today, never a screen.
//
// 🚨 IT READS, NEVER WRITES. The card reads the stored return plan and the record; it writes
// no attempt, no `SrsState` and no `MasteryState`. A break changes what the plan shows first,
// never an item (PIN-9).

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_builder.dart' show withOwnSheetItems;
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'plan_builder.dart';
import 'relaunch.dart';
import 'review_page.dart';

/// What the Welcome back card says.
class WelcomeBackSummary {
  const WelcomeBackSummary({
    required this.daysAway,
    required this.items,
    required this.newPaused,
  });

  /// Local days with no session since the last one.
  final int daysAway;

  /// The items in today's practice.
  final int items;

  /// The Welcome back plan holds no New entries.
  final bool newPaused;
}

/// Reads [launch]'s Welcome back plan into the card's summary. Writes nothing.
WelcomeBackSummary welcomeBackSummary(Launch launch) {
  final plan = launch.plan!;
  return WelcomeBackSummary(
    daysAway: launch.daysMissed,
    items: plan.entries.length,
    newPaused: plan.section(PlanSection.newItems).isEmpty,
  );
}

/// The line under the days away: the size of today's practice.
String welcomeBackLessonLine(int items) => items == 0
    ? 'Nothing to practice today.'
    : "Today's practice has ${_plural(items, 'item')}.";

/// The card's title.
const String kWelcomeBack = 'Welcome back';

/// The quiet way past the card to the Tonight card, for the rest of the day.
const String kWelcomeBackNotNow = 'Not now';

/// The line when New is paused: only for today, never until a backlog clears.
const String kWelcomeBackNewPaused =
    'New items are paused today, so you start with what you know.';

/// The line that says the break changed no item.
const String kWelcomeBackNothingReset = 'Nothing you learned was reset.';

String _plural(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';

class WelcomeBackWidget extends StatefulWidget {
  const WelcomeBackWidget({
    super.key,
    this.launch,
    this.store,
    this.catalog,
    this.clock = const SystemClock(),
    this.onStart,
    this.onLater,
  });

  /// Today's launch. Null runs `onLaunch` here.
  final Launch? launch;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog. Either way the items of the learner's own ready sheets
  /// follow (`withOwnSheetItems`).
  final ItemCatalog? catalog;
  final Clock clock;

  /// Start. Null opens the Review session.
  final VoidCallback? onStart;

  /// The quiet way past the card to the Tonight card ([kWelcomeBackNotNow]). Null hides it.
  final VoidCallback? onLater;

  @override
  State<WelcomeBackWidget> createState() => _WelcomeBackWidgetState();
}

class _WelcomeBackWidgetState extends State<WelcomeBackWidget> {
  JpStore? _store;

  /// The course catalog, loaded once.
  ItemCatalog? _courseCatalog;

  /// [_courseCatalog] with the items of the learner's own ready sheets.
  ItemCatalog? _catalog;
  WelcomeBackSummary? _summary;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final course =
          _courseCatalog ??= widget.catalog ?? await ItemCatalog.load();
      final lessons = widget.launch == null ? await launchLessons() : null;
      // The items of the learner's own ready sheets join, so the summary and the session
      // know the ones the plan holds (ownSheetItems, lesson_builder.dart). A given launch
      // reads no lessons, and the session skips an item its catalog does not know.
      final catalog = _catalog = withOwnSheetItems(course, lessons);
      final launch = widget.launch ??
          await onLaunch(widget.clock.now(), store, catalog,
              LaunchSettings(lessons: lessons));
      if (launch.plan == null) {
        throw StateError('no plan for today (${launch.decision.name})');
      }
      final summary = welcomeBackSummary(launch);
      if (mounted) setState(() => _summary = summary);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the welcome back summary');
      if (mounted) setState(() => _error = e);
    }
  }

  void _start() {
    final onStart = widget.onStart;
    if (onStart != null) {
      onStart();
    } else {
      openReviewSession(context,
          store: _store, catalog: _catalog, clock: widget.clock);
    }
  }

  /// A card that sizes to its lines, so it sits in Today's scrolling column.
  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final s = _summary;
    Widget card(List<Widget> children) => QrCard(
          key: const ValueKey('welcome-back-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        );
    Widget notNow() => Center(
          child: TextButton(
            onPressed: widget.onLater,
            child: Text(kWelcomeBackNotNow,
                style: qrText(t, size: 12.5, color: t.inkSubtle)),
          ),
        );
    if (s == null) {
      // A failed summary load keeps Not now, so the learner still reaches the Tonight card
      // for the day: the panel keeps this card's State until the next local day.
      return card([
        qrLoadingOr(context, _error, 'Could not load the return plan:'),
        if (_error != null && widget.onLater != null) notNow(),
      ]);
    }
    Widget line(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(text, style: qrText(t, size: 15)),
        );
    return card([
      Text(kWelcomeBack, style: qrTitle(t, size: 26)),
      const SizedBox(height: 14),
      line('You were away ${_plural(s.daysAway, 'day')}.'),
      line(welcomeBackLessonLine(s.items)),
      if (s.newPaused) line(kWelcomeBackNewPaused),
      const SizedBox(height: 4),
      Text(kWelcomeBackNothingReset, style: qrText(t, color: t.inkMuted)),
      const SizedBox(height: 24),
      QrLoudButton(label: 'Start', onPressed: _start),
      if (widget.onLater != null) notNow(),
    ]);
  }
}
