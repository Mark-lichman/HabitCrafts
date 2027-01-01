// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The sheet lesson page (plan 2026-12-19-navigation-and-journeys, Task 4, D1, D15). One page
// per sheet lesson, such as `L02.1`, at `/quietRoomSheetLesson?lesson=<lesson id>`. The page
// reads the course's lessons itself (`courseLessonSheets`), so a link or a web reload lands on
// the same lesson. A lesson id the course does not hold says so (S4).
//
// The page holds the lesson's parts ([SheetLessonPart]), in path order:
//   * Start lesson: the lesson's session (`openLessonSession`);
//   * Grammar: the grammar screen (`QuietRoomGrammarWidget`) on the sheet's number;
//   * Words: the word-card screen (`QuietRoomLessonWidget`) on the sheet's number;
//   * Speak this lesson: the speaking drill (`QuietRoomSpeakWidget`) on the sheet's number.
//     It sits here, not on the grammar screen;
//   * Review these: a [PracticeSessionWidget] over the lesson's due items only, soonest due
//     first. Off when nothing is due.
// The numbered screens key on the sheet's number (`LessonSheet.number`), which equals
// `ItemDef.lesson` (assumption A1). A part shows only where the catalog holds its material
// for that number ([sheetLessonParts]). An uploaded sheet carries no number, so it shows only
// Start lesson and Review these.
//
// The parts are a guided path (PIN-1). The loud button starts the path with Start lesson.
// When a part closes, the loud button becomes Next, which opens the part after it
// ([nextSheetLessonPart]). Every part also has its own row, so any part is one tap away. The
// one exception is Start lesson: until a part is done in this visit, its row is left out, so
// the loud button is the one Start lesson (plan 2026-12-30-lesson-end-and-fixes, PIN-4).
//
// Item rows list the lesson's items, each by its list label and meaning (Task 8). A row of an
// item the catalog holds opens the item page and shows the "Discuss with Mari" toggle for
// its item (`DiscussToggle`). A tap on the toggle sets or clears the mark and opens no page.
// A row of an item the catalog does not hold has no tap and no toggle.
//
// [openSheetLessonPage] opens the page: by route name under the app's router (`nav.dart`),
// else as a plain page with what the caller holds, as in a widget test.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrStudyScaffold, qrText, qrTitle;
import '/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show QuietRoomGrammarWidget;
import '/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart'
    show QuietRoomSpeakWidget;
import '/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart'
    show QuietRoomLessonWidget;
import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussToggle;
import '/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget, openItemDetail;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/review_page.dart'
    show QrLoudButton, qrLoadingOr;
import '/components/pages/quiet_room_mastery/scheduler.dart' show SrsState;
import '/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeBuilder;
import '/components/pages/quiet_room_mastery/topic_page_widget.dart'
    show openItemPage;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/report_caught.dart';
import '../tree/tree_panel_widget.dart' show lessonPillLabel;
import '../tree/lesson_pill.dart' show sheetNamesOf;
import '../tree/tree_labels.dart' show sheetBranchTitle;
import 'lesson_builder.dart' show courseLessonSheets, withOwnSheetItems;
import 'lesson_model.dart';
import 'lesson_session_page.dart'
    show findLesson, kLessonNotOpened, kLessonParam, openLessonSession;

/// One part of a sheet lesson, in path order.
enum SheetLessonPart {
  start('Start lesson'),
  grammar('Grammar'),
  words('Words'),
  speak('Speak this lesson'),
  review('Review these');

  const SheetLessonPart(this.label);

  /// The part's name on its row and on the Next button.
  final String label;
}

/// The loud button's label once [next] is the next part on the path.
String nextPartLabel(SheetLessonPart next) => 'Next: ${next.label}';

/// The line under Review these when none of the lesson's items is due.
const String kSheetNothingDueLine = 'Nothing in this lesson is due today.';

/// The line under Review these when [n] of the lesson's items are due.
String sheetDueTodayLine(int n) =>
    n == 1 ? '1 item due today' : '$n items due today';

/// The line under the page's title: the lesson's item count and minutes.
String sheetLessonLine(Lesson lesson) => [
      lesson.items.length == 1 ? '1 item' : '${lesson.items.length} items',
      '${lesson.shownMinutes} min',
    ].join(' · ');

/// The heading over the lesson's item rows.
const String kSheetLessonItemsHeading = 'In this lesson';

/// The key of the page's loud button: Start lesson, then Next.
const ValueKey<String> kSheetLessonLoudKey = ValueKey('sheet-lesson-loud');

/// The key of [part]'s own row.
ValueKey<String> sheetLessonPartKey(SheetLessonPart part) =>
    ValueKey('sheet-lesson-part ${part.name}');

/// The key of the item row of [itemId].
ValueKey<String> sheetLessonItemKey(String itemId) =>
    ValueKey('sheet-lesson-item $itemId');

/// The name the page title gives [sheet] among the course's [sheets], as Tonight names it
/// (`HomeLesson.titleOf`): its title ([sheetBranchTitle]), with its page position when another
/// page of its upload that holds a lesson reads the same name ([sheetNamesOf]), such as
/// "Snack menu, page 2". Pure.
String sheetLessonPageName(LessonSheet sheet, List<LessonSheet>? sheets) {
  final all = sheets ?? [sheet];
  final shown = [
    for (final s in all)
      if (s.lessons.isNotEmpty) s
  ];
  return sheetNamesOf(shown, all)[sheet.id] ?? sheetBranchTitle(sheet);
}

/// The parts of a lesson on [sheet], in path order. Pure.
///
/// Every lesson has Start lesson and Review these. Grammar and Speak this lesson show only where
/// [catalog] holds a grammar point of the sheet's number, Words only where it holds a word of
/// it. A sheet with no number, such as an uploaded one, has neither.
List<SheetLessonPart> sheetLessonParts(LessonSheet sheet, ItemCatalog catalog) {
  final n = sheet.number;
  bool holds(ItemKind kind) =>
      n != null && catalog.items.any((i) => i.kind == kind && i.lesson == n);
  final grammar = holds(ItemKind.grammar);
  return [
    SheetLessonPart.start,
    if (grammar) SheetLessonPart.grammar,
    if (holds(ItemKind.word)) SheetLessonPart.words,
    if (grammar) SheetLessonPart.speak,
    SheetLessonPart.review,
  ];
}

/// The part after [done] among [parts], or null when [done] is the last. Pure.
SheetLessonPart? nextSheetLessonPart(
    List<SheetLessonPart> parts, SheetLessonPart done) {
  final i = parts.indexOf(done);
  return i < 0 || i + 1 >= parts.length ? null : parts[i + 1];
}

/// The ids of [lesson]'s items that are due on or before [today], soonest due first, then in
/// lesson order. An item is due on its schedule's due day ([srs]), else on its earliest seed
/// day ([seeds]). An id [known] rejects is left out. Pure.
List<String> sheetLessonDueIds(
  Lesson lesson, {
  required Map<String, SrsState> srs,
  required List<SeedEvent> seeds,
  required int today,
  required bool Function(String id) known,
}) {
  final seedDue = <String, int>{};
  for (final s in seeds) {
    final had = seedDue[s.itemId];
    if (had == null || s.dueDay < had) seedDue[s.itemId] = s.dueDay;
  }
  final seen = <String>{};
  final due = <(String, int, int)>[];
  for (final item in lesson.items) {
    final id = item.id;
    if (!seen.add(id) || !known(id)) continue;
    final day = srs[id]?.dueDay ?? seedDue[id];
    if (day != null && day <= today) due.add((id, day, due.length));
  }
  due.sort((a, b) {
    final byDay = a.$2.compareTo(b.$2);
    return byDay != 0 ? byDay : a.$3.compareTo(b.$3);
  });
  return [for (final d in due) d.$1];
}

/// Opens the page of the lesson [lessonId], and completes when it closes.
///
/// Under the app's router it pushes the sheet lesson route, so the web address names the
/// lesson. With no router, as in a widget test, it pushes [SheetLessonPage] with what the
/// caller already holds.
Future<void> openSheetLessonPage(
  BuildContext context,
  String lessonId, {
  JpStore? store,
  List<LessonSheet>? sheets,
  ItemCatalog? catalog,
  Clock clock = const SystemClock(),
  SessionProbeBuilder? probeBuilder,
}) async {
  if (GoRouter.maybeOf(context) != null) {
    await context.pushNamed<void>(SheetLessonPage.routeName,
        queryParameters: {kLessonParam: lessonId});
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => SheetLessonPage(
      lessonId: lessonId,
      store: store,
      sheets: sheets,
      catalog: catalog,
      clock: clock,
      probeBuilder: probeBuilder,
    ),
  ));
}

/// One sheet lesson's page. See the file comment.
class SheetLessonPage extends StatefulWidget {
  const SheetLessonPage({
    super.key,
    required this.lessonId,
    this.store,
    this.sheets,
    this.catalog,
    this.clock = const SystemClock(),
    this.probeBuilder,
  });

  static String routeName = 'quietRoomSheetLesson';
  static String routePath = '/quietRoomSheetLesson';

  /// The lesson's id, such as `L02.1`.
  final String lessonId;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null reads the course's lessons (`courseLessonSheets`).
  final List<LessonSheet>? sheets;

  /// Null loads the course catalog, or none for an account with no course
  /// (`ItemCatalog.loadOrNoCourse`). Either way the items of the learner's own ready sheets
  /// follow (`withOwnSheetItems`).
  final ItemCatalog? catalog;
  final Clock clock;

  /// Null loads the session's standard probe builder for Review these.
  final SessionProbeBuilder? probeBuilder;

  @override
  State<SheetLessonPage> createState() => _SheetLessonPageState();
}

class _SheetLessonPageState extends State<SheetLessonPage> {
  JpStore? _store;
  List<LessonSheet>? _sheets;

  /// The course catalog alone, without the items of the learner's own sheets.
  ItemCatalog? _courseCatalog;

  /// The course catalog with the items of the learner's own ready sheets.
  ItemCatalog? _catalog;
  Lesson? _lesson;
  LessonSheet? _sheet;
  List<SheetLessonPart> _parts = const [];
  List<String> _dueIds = const [];
  Object? _error;

  /// The last part the learner opened and closed. Null before the first.
  SheetLessonPart? _done;

  /// Bumped per load, so a load overtaken by a newer one changes nothing.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final sheets = _sheets ??= widget.sheets ?? await courseLessonSheets();
      final course = _courseCatalog ??=
          widget.catalog ?? await ItemCatalog.loadOrNoCourse();
      final catalog = _catalog ??= withOwnSheetItems(course, sheets);
      final found = findLesson(sheets, widget.lessonId);
      if (found == null) {
        throw StateError('no lesson ${widget.lessonId} in your course');
      }
      final due = sheetLessonDueIds(
        found.$1,
        srs: await store.allSrs(),
        seeds: await store.seeds(),
        today: widget.clock.today(),
        known: (id) => catalog.byId(id) != null,
      );
      if (!mounted || load != _loads) return;
      setState(() {
        _lesson = found.$1;
        _sheet = found.$2;
        _parts = sheetLessonParts(found.$2, catalog);
        _dueIds = due;
        _error = null;
      });
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while opening the sheet lesson page of ${widget.lessonId}');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// Opens [part], and when it closes, moves the path on past it and reads the record again.
  Future<void> _open(SheetLessonPart part) async {
    switch (part) {
      case SheetLessonPart.start:
        await openLessonSession(context, _lesson!.id,
            store: _store,
            sheets: _sheets,
            lookup: _catalog!.byId,
            clock: widget.clock);
      case SheetLessonPart.grammar:
        await _push(
            QuietRoomGrammarWidget.routeName,
            () => QuietRoomGrammarWidget(
                  initialLesson: _sheet!.number,
                  store: _store,
                  itemLookup: _catalog!.byId,
                  clock: widget.clock,
                ));
      case SheetLessonPart.words:
        await _push(
            QuietRoomLessonWidget.routeName,
            () => QuietRoomLessonWidget(
                  initialLesson: _sheet!.number,
                  store: _store,
                  items: _catalog!.byId,
                  clock: widget.clock,
                ));
      case SheetLessonPart.speak:
        await _push(QuietRoomSpeakWidget.routeName,
            () => QuietRoomSpeakWidget(lesson: _sheet!.number, store: _store));
      case SheetLessonPart.review:
        if (_dueIds.isEmpty) return;
        final catalog = _catalog!;
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => QrStudyScaffold(
            child: PracticeSessionWidget(
              items: [for (final id in _dueIds) catalog.byId(id)!],
              store: _store!,
              catalog: catalog,
              clock: widget.clock,
              probeBuilder: widget.probeBuilder,
            ),
          ),
        ));
    }
    if (!mounted) return;
    setState(() => _done = part);
    await _load();
  }

  /// A numbered screen on the sheet's number: by route name under the app's router, so the
  /// web address names it, else as a plain page over what this page holds.
  Future<void> _push(String routeName, Widget Function() screen) async {
    if (GoRouter.maybeOf(context) != null) {
      await context.pushNamed<void>(routeName,
          queryParameters: {'lesson': '${_sheet!.number}'});
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen()));
  }

  /// Opens the item page of [itemId], and when it closes, reads the record again.
  ///
  /// A course item opens by route name under the app's router (`openItemPage`). The item
  /// route loads the course catalog alone, which holds no item of an uploaded sheet, so such
  /// an item opens as a plain page over the catalog this page holds.
  Future<void> _openItem(String itemId) async {
    if (_courseCatalog?.byId(itemId) != null) {
      await openItemPage(context, itemId,
          store: widget.store,
          catalog: _catalog,
          clock: widget.clock,
          probeBuilder: widget.probeBuilder);
    } else {
      await openItemDetail(context, itemId,
          store: _store,
          catalog: _catalog,
          clock: widget.clock,
          probeBuilder: widget.probeBuilder);
    }
    if (mounted) await _load();
  }

  VoidCallback? _onTap(SheetLessonPart part) =>
      part == SheetLessonPart.review && _dueIds.isEmpty
          ? null
          : () => unawaited(_open(part));

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson, sheet = _sheet;
    if (lesson == null || sheet == null) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, kLessonNotOpened));
    }
    final t = QuietRoomTokens.of(context);
    final done = _done;
    final next = done == null
        ? SheetLessonPart.start
        : nextSheetLessonPart(_parts, done);
    Widget note(String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(text, style: qrText(t, size: 13.5, color: t.inkMuted)),
        );
    Widget partRow(SheetLessonPart part) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SizedBox(
            height: QuietRoomMetrics.targetMin,
            width: double.infinity,
            child: OutlinedButton(
              key: sheetLessonPartKey(part),
              onPressed: _onTap(part),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                    color: part == next ? t.brand600 : t.borderControl),
                shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(QuietRoomMetrics.radiusSm)),
              ),
              child: Text(part.label,
                  style: qrText(t,
                      size: 15, weight: FontWeight.w600, color: t.ink)),
            ),
          ),
        );
    Widget itemRow(LessonItem item) {
      final known = _catalog!.byId(item.id) != null;
      final labels = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.listLabel,
              style: qrText(t,
                  size: 16, weight: FontWeight.w600, color: t.inkStrong)),
          if (item.en.isNotEmpty && !item.sameKana) ...[
            const SizedBox(height: 2),
            Text(item.en, style: qrText(t, size: 13, color: t.inkMuted)),
          ],
        ],
      );
      final row = Container(
        constraints:
            const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: t.border))),
        child: !known
            ? labels
            : Row(children: [
                Expanded(child: labels),
                const SizedBox(width: 10),
                // Keyed per load, so a mark made on the item page shows after the
                // return: a new state reads the mark again.
                Flexible(
                  child: DiscussToggle(
                      key: ValueKey('discuss ${item.id} $_loads'),
                      itemId: item.id,
                      store: _store,
                      clock: widget.clock),
                ),
              ]),
      );
      return KeyedSubtree(
        key: sheetLessonItemKey(item.id),
        child: !known
            ? row
            : Material(
                type: MaterialType.transparency,
                child: InkWell(
                    onTap: () => unawaited(_openItem(item.id)), child: row),
              ),
      );
    }

    final seen = <String>{};
    final rows = <Widget>[
      Text(
          lessonPillLabel(lesson,
              sheetTitle: sheetLessonPageName(sheet, _sheets)),
          style: qrTitle(t, size: 26)),
      note(sheetLessonLine(lesson)),
      Padding(
        padding: const EdgeInsets.only(top: 18),
        child: next == null
            ? const SizedBox.shrink()
            : QrLoudButton(
                key: kSheetLessonLoudKey,
                label: done == null ? next.label : nextPartLabel(next),
                onPressed: _onTap(next)),
      ),
      // Before the first part is done, the loud button is the one Start lesson.
      for (final part in _parts)
        if (done != null || part != SheetLessonPart.start) partRow(part),
      note(_dueIds.isEmpty
          ? kSheetNothingDueLine
          : sheetDueTodayLine(_dueIds.length)),
      Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 4),
        child: Text(kSheetLessonItemsHeading,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkStrong)),
      ),
      for (final item in lesson.items)
        if (seen.add(item.id)) itemRow(item),
    ];
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: rows,
      ),
    );
  }
}
