// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Studied toggle on the sheets (plan 2026-11-30, Task 13, D10, End state 14).
//
// Each word list and each grammar lesson has a Studied toggle. A change writes one `studied`
// event (studied.dart `setStudied`), so it syncs and the next daily practice reads it: an item on
// a studied lesson is met, and it goes straight to practice with no teach card. An item on no studied
// lesson is new, and opens with a teach card.
//
// The toggle says what it moved ([studiedMove], [studiedMoveNotice]): the untouched items whose
// "met" changed, goal items first. "3 goal words move from new to practice." An item already in
// Learning, waiting or Mastered moves nowhere: a studied change never touches its progress. A
// word that a word on another studied lesson already meets (same hiragana and meaning) does not
// move either. Nor does a word the lessons merged into another word of its sheet
// (`loadMergedWords`, lesson_builder.dart): its partner stands for it, also as a goal word.
//
// [StudiedLessonToggle] is the toggle of one lesson: the grammar screen and the Sheets list
// ([StudiedSheetsList]) show it. A Sheets row opens its lesson's sheet lesson page on a tap
// outside the switch ([openLessonPageRoute], onboarding plan 2026-12-11, Task 22; plan
// 2026-12-19-navigation-and-journeys, Task 6, which deleted the numbered lesson page). The
// Library no longer shows the Sheets list: the Library's Lessons chip took the Sheets tab's
// place (plan 2026-12-16-lessons-and-learning-tree, Task 12, D13; plan 2026-12-26, Task 3.1).
//
// [SheetStudiedSwitch] is the switch of one sheet: a course lesson's word list and grammar
// together. It sits under each course sheet's lessons on the Library's Lessons chip (Task 12,
// D14, PIN-14; plan 2026-12-26, Task 3.1). A tap shows a one-line preview of what moves
// ([previewSheetStudied]) and a confirm, and only Confirm writes ([changeSheetStudied]).
//
// The goal items come from the shared goal source by default (`SharedGoalSource`,
// goal_source.dart): the signed-in learner's goal store, or no goals when signed out.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart' show MergedWords;
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/lesson_catalog.dart' show LessonCatalog;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/lessons/lesson_builder.dart' show loadMergedWords;
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart' show QrCard, qrText;
import 'attempt.dart' show ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import '/quiet_room/lessons/sheet_lesson_page.dart' show openSheetLessonPage;
import 'mastery_rule.dart' show MasteryStatus;
import 'seed.dart' show SeedLessons;
import 'session_widget.dart' show courseSheetLessonId;
import 'studied.dart';

/// The label beside every Studied switch.
const String kStudiedLabel = 'Studied';

/// The notice after a change that did not save.
const String kStudiedNotSaved = 'That change was not saved.';

/// The notice after a change that saved, when the read of what it moved failed.
const String kStudiedSavedMoveUnknown =
    'Saved. Open the lesson to see what moved.';

/// The key of the switch of [lesson] of [kind]: `studied-words-12`, `studied-grammar-26`.
ValueKey<String> studiedSwitchKey(StudiedKind kind, int lesson) =>
    ValueKey('studied-${kind.wire}-$lesson');

/// The key of the Sheets row of [lesson] of [kind], whose tap opens the lesson's sheet lesson
/// page: `sheet-open-words-12`.
ValueKey<String> sheetOpenKey(StudiedKind kind, int lesson) =>
    ValueKey('sheet-open-${kind.wire}-$lesson');

/// Opens the sheet lesson page of the course's 第[lesson]課 (its first lesson,
/// [courseSheetLessonId]) and completes when it closes: by route name under the app's router,
/// else as a plain page over [store] and [catalog] (`openSheetLessonPage`). The Sheets list
/// ([StudiedSheetsList], hosted by no screen, kept for its tests) opens a lesson this way.
Future<void> openLessonPageRoute(BuildContext context, int lesson,
        {JpStore? store, ItemCatalog? catalog}) =>
    openSheetLessonPage(context, courseSheetLessonId(lesson),
        store: store, catalog: catalog);

/// What one studied change moved: the untouched items whose "met" changed.
class StudiedMove {
  const StudiedMove({
    required this.toPractice,
    this.goalItems = const [],
    this.otherItems = const [],
    this.known = true,
  });

  /// True: from new to practice (marked studied). False: from practice to new.
  final bool toPractice;

  /// False when the change saved but the read of what it moved failed: the move is unknown, so
  /// [goalItems] and [otherItems] are empty without meaning that nothing moved.
  final bool known;

  /// The moved items an open small goal uses, in catalog order.
  final List<ItemDef> goalItems;

  /// The other moved items, in catalog order.
  final List<ItemDef> otherItems;

  bool get isEmpty => goalItems.isEmpty && otherItems.isEmpty;
}

/// What moved when the studied set went from [before] to [after] (see the file comment). An item
/// moves when it is untouched (no state in [statuses], or [MasteryStatus.neu]) and its "met"
/// ([metItems]) differs between the two sets. [goalIds] marks the goal items. A word that
/// [mergedWords] folds into its partner never moves, because no lesson teaches it. Its partner
/// takes its goal place, as in the daily practice (`buildPlan`, plan_builder.dart). Pure.
StudiedMove studiedMove({
  required Iterable<ItemDef> items,
  required SeedLessons before,
  required SeedLessons after,
  required Map<String, MasteryStatus> statuses,
  Set<String> goalIds = const {},
  MergedWords mergedWords = const {},
}) {
  final all = items.toList();
  final metBefore = metItems(all, before);
  final metAfter = metItems(all, after);
  final goalSet = {for (final g in goalIds) mergedWords[g] ?? g};
  final goal = <ItemDef>[];
  final other = <ItemDef>[];
  var toPractice = true;
  for (final i in all) {
    if (mergedWords.containsKey(i.id)) continue;
    final was = metBefore.contains(i.id);
    final now = metAfter.contains(i.id);
    if (was == now) continue;
    if ((statuses[i.id] ?? MasteryStatus.neu) != MasteryStatus.neu) continue;
    toPractice = now;
    (goalSet.contains(i.id) ? goal : other).add(i);
  }
  // One change turns one lesson on or off, so every moved item goes the same way. With nothing
  // moved, the direction follows the sets.
  if (goal.isEmpty && other.isEmpty) {
    toPractice = metAfter.length >= metBefore.length;
  }
  return StudiedMove(
      toPractice: toPractice, goalItems: goal, otherItems: other);
}

/// The noun of [items]: words, grammar points, or items when the kinds mix.
String _noun(List<ItemDef> items) {
  final n = items.length;
  bool all(bool Function(ItemDef) test) => items.every(test);
  if (all((i) => i.kind == ItemKind.word)) return n == 1 ? 'word' : 'words';
  if (all((i) => i.kind == ItemKind.grammar || i.kind == ItemKind.particle)) {
    return n == 1 ? 'grammar point' : 'grammar points';
  }
  return n == 1 ? 'item' : 'items';
}

/// The notice a toggle shows: "3 goal words move from new to practice.", "3 goal words and
/// 9 other words move from new to practice.", "12 words move from practice to new.", or
/// "Nothing moves from new to practice." when nothing moved, or [kStudiedSavedMoveUnknown] when
/// the move is unknown ([StudiedMove.known]). Pure.
String studiedMoveNotice(StudiedMove m) {
  if (!m.known) return kStudiedSavedMoveUnknown;
  final way = m.toPractice ? 'from new to practice' : 'from practice to new';
  final goal = m.goalItems, other = m.otherItems;
  if (goal.isEmpty && other.isEmpty) return 'Nothing moves $way.';
  final parts = [
    if (goal.isNotEmpty) '${goal.length} goal ${_noun(goal)}',
    if (other.isNotEmpty)
      '${other.length} ${goal.isEmpty ? '' : 'other '}${_noun(other)}',
  ];
  final total = goal.length + other.length;
  return '${parts.join(' and ')} ${total == 1 ? 'moves' : 'move'} $way.';
}

/// The goal item ids of [goals], or none when they fail to load (reported, S4): a goal load
/// never stops a studied change.
Future<Set<String>> _goalIds(GoalSource goals) async {
  try {
    return (await goals.load()).goalItemIds().toSet();
  } on Object catch (e, s) {
    reportCaught(e, s, reason: 'while loading the goals for a studied change');
    return const {};
  }
}

/// Marks [lesson] of [kind] studied ([on]) or not in [store], and returns what moved. A lesson
/// already in that state writes no event and moves nothing. An empty move takes its direction
/// from [on], so an off-switch never reads "from new to practice". A read after the write that
/// fails is reported and returns an unknown move ([StudiedMove.known] false): the event is
/// stored, so the change reads as saved, but the notice claims no count.
Future<StudiedMove> changeStudied(
  JpStore store,
  ItemCatalog catalog,
  StudiedKind kind,
  int lesson,
  bool on, {
  GoalSource goals = const SharedGoalSource(),
  Future<MergedWords> Function() loadMerged = loadMergedWords,
}) async {
  final before = await studiedLessons(store);
  final held =
      (kind == StudiedKind.words ? before.wordLessons : before.grammarLessons)
          .contains(lesson);
  if (held == on) return StudiedMove(toPractice: on);
  await setStudied(store, kind, lesson, on);
  try {
    final after = await studiedLessons(store);
    final mastery = await store.allMastery();
    final move = studiedMove(
      items: catalog.items,
      before: before,
      after: after,
      statuses: {for (final e in mastery.entries) e.key: e.value.status},
      goalIds: await _goalIds(goals),
      mergedWords: await loadMerged(),
    );
    return move.isEmpty ? StudiedMove(toPractice: on) : move;
  } on Object catch (e, s) {
    reportCaught(e, s,
        reason: 'while reading what a saved studied change moved');
    return StudiedMove(toPractice: on, known: false);
  }
}

/// The Studied toggle of one lesson, with the notice of its last change.
class StudiedLessonToggle extends StatefulWidget {
  const StudiedLessonToggle({
    super.key,
    required this.kind,
    required this.lesson,
    this.title,
    this.subtitle,
    this.initialOn,
    this.store,
    this.catalog,
    this.goals = const SharedGoalSource(),
    this.onChanged,
  });

  final StudiedKind kind;
  final int lesson;

  /// Called with the new state after a change saves, so a caller that holds the studied set
  /// (the Sheets list) keeps it current.
  final ValueChanged<bool>? onChanged;

  /// Shown before the switch; null shows only [kStudiedLabel].
  final String? title;
  final String? subtitle;

  /// The switch's state when the caller already read it; null reads it from the store.
  final bool? initialOn;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the catalog (`ItemCatalog.load`).
  final ItemCatalog? catalog;

  /// The goals whose items a notice names as goal items.
  final GoalSource goals;

  @override
  State<StudiedLessonToggle> createState() => _StudiedLessonToggleState();
}

class _StudiedLessonToggleState extends State<StudiedLessonToggle> {
  bool? _on;
  bool _busy = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _on = widget.initialOn;
    if (_on == null) _read();
  }

  @override
  void didUpdateWidget(StudiedLessonToggle old) {
    super.didUpdateWidget(old);
    if (old.kind != widget.kind ||
        old.lesson != widget.lesson ||
        old.store != widget.store) {
      _on = widget.initialOn;
      _notice = null;
      if (_on == null) _read();
    }
  }

  Future<JpStore> _store() async => widget.store ?? await sharedJpStore();

  bool _holds(SeedLessons s) =>
      (widget.kind == StudiedKind.words ? s.wordLessons : s.grammarLessons)
          .contains(widget.lesson);

  Future<void> _read() async {
    final kind = widget.kind, lesson = widget.lesson;
    try {
      final on = _holds(await studiedLessons(await _store()));
      if (mounted && kind == widget.kind && lesson == widget.lesson) {
        setState(() => _on = on);
      }
    } catch (e, s) {
      // The switch stays hidden: a read that failed must not show a wrong state.
      reportCaught(e, s, reason: 'while reading the studied lessons');
    }
  }

  Future<void> _change(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    // The lesson this change saves. An unkeyed toggle (the grammar screen) keeps its State when
    // the lesson changes, so the result lands only if the toggle still shows this lesson.
    final kind = widget.kind, lesson = widget.lesson;
    final onChanged = widget.onChanged;
    String notice;
    var saved = false;
    try {
      final catalog = widget.catalog ?? await ItemCatalog.load();
      final move = await changeStudied(
          await _store(), catalog, kind, lesson, on,
          goals: widget.goals);
      notice = studiedMoveNotice(move);
      saved = true;
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving a studied change');
      notice = kStudiedNotSaved;
    }
    if (saved) onChanged?.call(on);
    if (!mounted) return;
    final same = kind == widget.kind && lesson == widget.lesson;
    setState(() {
      _busy = false;
      if (!same) return;
      if (saved) _on = on;
      _notice = notice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final on = _on;
    final title = widget.title, subtitle = widget.subtitle, notice = _notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title,
                      style: qrText(t,
                          size: 15,
                          weight: FontWeight.w600,
                          color: t.inkStrong)),
                if (subtitle != null)
                  Text(subtitle,
                      style: qrText(t, size: 12.5, color: t.inkMuted)),
                if (title == null)
                  Text(kStudiedLabel,
                      style: qrText(t,
                          size: 14, weight: FontWeight.w600, color: t.ink)),
              ],
            ),
          ),
          if (title != null) ...[
            Text(kStudiedLabel, style: qrText(t, size: 13, color: t.inkMuted)),
            const SizedBox(width: 6),
          ],
          SizedBox(
            height: QuietRoomMetrics.targetMin,
            child: on == null
                ? const SizedBox(width: 48)
                : Semantics(
                    label: '$kStudiedLabel ${title ?? ''}'.trim(),
                    child: Switch(
                      key: studiedSwitchKey(widget.kind, widget.lesson),
                      value: on,
                      activeThumbColor: t.brand600,
                      onChanged: _busy ? null : _change,
                    ),
                  ),
          ),
        ]),
        if (notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(notice,
                key: ValueKey(
                    'studied-notice-${widget.kind.wire}-${widget.lesson}'),
                style: qrText(t, size: 13, color: t.inkMuted)),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// The Studied switch of one sheet, under each course sheet's lessons on the Library's Lessons
// chip (plan 2026-12-16-lessons-and-learning-tree, Task 12, D14, PIN-14; plan 2026-12-26,
// Task 3.1)

/// The title of the confirm when a sheet's switch turns on.
const String kSheetStudiedOnTitle = 'Mark this sheet studied?';

/// The title of the confirm when a sheet's switch turns off.
const String kSheetStudiedOffTitle = 'Mark this sheet not studied?';

/// The confirm's buttons.
const String kStudiedConfirm = 'Confirm';
const String kStudiedCancel = 'Cancel';

/// The preview line when the read of what a change would move failed.
const String kStudiedPreviewUnknown = 'Could not read what this change moves.';

/// The key of the Studied switch of the sheet of course lesson [lesson]: `studied-sheet-30`.
ValueKey<String> sheetStudiedSwitchKey(int lesson) =>
    ValueKey('studied-sheet-$lesson');

/// The key of the notice under the sheet switch of [lesson] after a change.
ValueKey<String> sheetStudiedNoticeKey(int lesson) =>
    ValueKey('studied-sheet-notice-$lesson');

/// The keys of the confirm's preview line and its two buttons.
const ValueKey<String> kStudiedPreviewKey = ValueKey('studied-preview');
const ValueKey<String> kStudiedConfirmKey = ValueKey('studied-confirm');
const ValueKey<String> kStudiedCancelKey = ValueKey('studied-cancel');

/// The kinds the sheet of course lesson [lesson] holds in [catalog], words before grammar:
/// its word list, its grammar lesson, or both. Empty when no item of [catalog] is on it.
/// Pure.
List<StudiedKind> sheetStudiedKinds(ItemCatalog catalog, int lesson) {
  final held = {
    for (final s in studiedSheetsOf(catalog))
      if (s.lesson == lesson) s.kind
  };
  return [
    for (final k in StudiedKind.values)
      if (held.contains(k)) k
  ];
}

Set<int> _lessonsOf(SeedLessons set, StudiedKind kind) =>
    kind == StudiedKind.words ? set.wordLessons : set.grammarLessons;

/// True when [set] holds [lesson] for every kind in [kinds]. False for no kinds. Pure.
bool sheetStudied(SeedLessons set, int lesson, List<StudiedKind> kinds) =>
    kinds.isNotEmpty && kinds.every((k) => _lessonsOf(set, k).contains(lesson));

/// [set] with [lesson] of every kind in [kinds] marked studied ([on]) or not. Every other
/// lesson stays as [set] holds it. Pure.
SeedLessons withSheetStudied(
    SeedLessons set, int lesson, List<StudiedKind> kinds, bool on) {
  Set<int> moved(Set<int> held) =>
      on ? {...held, lesson} : ({...held}..remove(lesson));
  return SeedLessons(
    wordLessons: kinds.contains(StudiedKind.words)
        ? moved(set.wordLessons)
        : set.wordLessons,
    grammarLessons: kinds.contains(StudiedKind.grammar)
        ? moved(set.grammarLessons)
        : set.grammarLessons,
  );
}

/// What the studied set going from [before] to [after] moves in [store], goal items first.
Future<StudiedMove> _moveIn(
    JpStore store,
    ItemCatalog catalog,
    SeedLessons before,
    SeedLessons after,
    GoalSource goals,
    Future<MergedWords> Function() loadMerged) async {
  final mastery = await store.allMastery();
  return studiedMove(
    items: catalog.items,
    before: before,
    after: after,
    statuses: {for (final e in mastery.entries) e.key: e.value.status},
    goalIds: await _goalIds(goals),
    mergedWords: await loadMerged(),
  );
}

/// What marking the sheet of [lesson] studied ([on]) or not would move, with nothing
/// written. An empty move takes its direction from [on]. A failed read is reported and
/// gives an unknown move ([StudiedMove.known] false).
Future<StudiedMove> previewSheetStudied(
  JpStore store,
  ItemCatalog catalog,
  int lesson,
  bool on, {
  GoalSource goals = const SharedGoalSource(),
  Future<MergedWords> Function() loadMerged = loadMergedWords,
}) async {
  try {
    final before = await studiedLessons(store);
    final after = withSheetStudied(
        before, lesson, sheetStudiedKinds(catalog, lesson), on);
    final move =
        await _moveIn(store, catalog, before, after, goals, loadMerged);
    return move.isEmpty ? StudiedMove(toPractice: on) : move;
  } on Object catch (e, s) {
    reportCaught(e, s,
        reason: 'while reading what a studied change would move');
    return StudiedMove(toPractice: on, known: false);
  }
}

/// The confirm's preview line of [m]: the notice the change would show, or
/// [kStudiedPreviewUnknown] when the move is unknown. Pure.
String studiedPreviewLine(StudiedMove m) =>
    m.known ? studiedMoveNotice(m) : kStudiedPreviewUnknown;

/// Marks the sheet of [lesson] studied ([on]) or not in [store], and returns what moved. It
/// writes one `studied` event for each kind of the sheet whose state differs, and touches
/// no other lesson. A sheet already in that state writes nothing and moves nothing. A read
/// after the writes that fails is reported and returns an unknown move, as [changeStudied]
/// does.
Future<StudiedMove> changeSheetStudied(
  JpStore store,
  ItemCatalog catalog,
  int lesson,
  bool on, {
  GoalSource goals = const SharedGoalSource(),
  Future<MergedWords> Function() loadMerged = loadMergedWords,
}) async {
  final before = await studiedLessons(store);
  final writes = [
    for (final k in sheetStudiedKinds(catalog, lesson))
      if (_lessonsOf(before, k).contains(lesson) != on) k
  ];
  if (writes.isEmpty) return StudiedMove(toPractice: on);
  for (final k in writes) {
    await setStudied(store, k, lesson, on);
  }
  try {
    final after = await studiedLessons(store);
    final move =
        await _moveIn(store, catalog, before, after, goals, loadMerged);
    return move.isEmpty ? StudiedMove(toPractice: on) : move;
  } on Object catch (e, s) {
    reportCaught(e, s,
        reason: 'while reading what a saved studied change moved');
    return StudiedMove(toPractice: on, known: false);
  }
}

/// Asks whether to make a sheet change: [on] picks the title, [preview] is the line of what
/// moves. True means Confirm.
Future<bool> confirmSheetStudied(
        BuildContext context, bool on, String preview) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(on ? kSheetStudiedOnTitle : kSheetStudiedOffTitle),
        content: Text(preview, key: kStudiedPreviewKey),
        actions: [
          TextButton(
              key: kStudiedCancelKey,
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(kStudiedCancel)),
          TextButton(
              key: kStudiedConfirmKey,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(kStudiedConfirm)),
        ],
      ),
    ) ??
    false;

/// The Studied switch of one sheet, under each course sheet's lessons on the Library's Lessons
/// chip: course lesson [lesson], its word list and its grammar together. A tap shows the
/// preview line and a confirm ([confirmSheetStudied]), and only Confirm writes
/// ([changeSheetStudied]). After a change it shows what moved. A sheet with no item in the
/// catalog shows nothing, and so does a failed read (reported).
class SheetStudiedSwitch extends StatefulWidget {
  const SheetStudiedSwitch({
    super.key,
    required this.lesson,
    this.store,
    this.catalog,
    this.goals = const SharedGoalSource(),
  });

  final int lesson;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the catalog (`ItemCatalog.load`).
  final ItemCatalog? catalog;

  /// The goals whose items the preview names as goal items.
  final GoalSource goals;

  @override
  State<SheetStudiedSwitch> createState() => _SheetStudiedSwitchState();
}

class _SheetStudiedSwitchState extends State<SheetStudiedSwitch> {
  ItemCatalog? _catalog;
  List<StudiedKind> _kinds = const [];
  bool? _on;
  bool _busy = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _read();
  }

  /// A State reused for another sheet reads that sheet afresh, as [StudiedLessonToggle] does.
  @override
  void didUpdateWidget(SheetStudiedSwitch old) {
    super.didUpdateWidget(old);
    if (old.lesson != widget.lesson ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _catalog = null;
      _kinds = const [];
      _on = null;
      _notice = null;
      _read();
    }
  }

  Future<JpStore> _store() async => widget.store ?? await sharedJpStore();

  Future<void> _read() async {
    // The sheet this read is for. A result for a sheet the switch no longer shows is dropped.
    final lesson = widget.lesson;
    try {
      final catalog = widget.catalog ?? await ItemCatalog.load();
      final kinds = sheetStudiedKinds(catalog, lesson);
      final on = kinds.isEmpty
          ? null
          : sheetStudied(await studiedLessons(await _store()), lesson, kinds);
      if (!mounted || lesson != widget.lesson) return;
      setState(() {
        _catalog = catalog;
        _kinds = kinds;
        _on = on;
      });
    } catch (e, s) {
      // The switch stays hidden: a read that failed must not show a wrong state.
      reportCaught(e, s, reason: 'while reading the studied state of a sheet');
    }
  }

  Future<void> _change(bool on) async {
    final catalog = _catalog;
    if (_busy || catalog == null) return;
    setState(() => _busy = true);
    // The sheet this change previews and saves. The learner confirms this sheet's preview,
    // so the write names it too, and the result lands only if the switch still shows it.
    final lesson = widget.lesson;
    try {
      final store = await _store();
      final preview = await previewSheetStudied(store, catalog, lesson, on,
          goals: widget.goals);
      if (!mounted || lesson != widget.lesson) return;
      if (!await confirmSheetStudied(
          context, on, studiedPreviewLine(preview))) {
        return;
      }
      String notice;
      var saved = false;
      try {
        final move = await changeSheetStudied(store, catalog, lesson, on,
            goals: widget.goals);
        notice = studiedMoveNotice(move);
        saved = true;
      } catch (e, s) {
        reportCaught(e, s, reason: 'while saving a studied change of a sheet');
        notice = kStudiedNotSaved;
      }
      if (!mounted || lesson != widget.lesson) return;
      setState(() {
        if (saved) _on = on;
        _notice = notice;
      });
    } catch (e, s) {
      reportCaught(e, s, reason: 'while changing the studied state of a sheet');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = _on;
    if (on == null || _kinds.isEmpty) return const SizedBox.shrink();
    final t = QuietRoomTokens.of(context);
    final notice = _notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Expanded(
            child: Text(kStudiedLabel,
                style: qrText(t, size: 13, color: t.inkMuted)),
          ),
          SizedBox(
            height: QuietRoomMetrics.targetMin,
            child: Semantics(
              label: '$kStudiedLabel ${lessonLabel(widget.lesson)}',
              child: Switch(
                key: sheetStudiedSwitchKey(widget.lesson),
                value: on,
                activeThumbColor: t.brand600,
                onChanged: _busy ? null : _change,
              ),
            ),
          ),
        ]),
        if (notice != null)
          Text(notice,
              key: sheetStudiedNoticeKey(widget.lesson),
              style: qrText(t, size: 13, color: t.inkMuted)),
      ],
    );
  }
}

/// One sheet the Sheets list shows: a word list or a grammar lesson, and its item count.
typedef StudiedSheet = ({StudiedKind kind, int lesson, int items});

/// Every word list and every grammar lesson in [catalog], word lists first, each in lesson
/// order. A grammar lesson holds its grammar points and the particles it teaches. Pure.
List<StudiedSheet> studiedSheetsOf(ItemCatalog catalog) {
  final words = <int, int>{};
  final grammar = <int, int>{};
  for (final i in catalog.items) {
    final lesson = i.lesson;
    if (lesson == null || i.isFoundation) continue;
    switch (i.kind) {
      case ItemKind.word:
        words[lesson] = (words[lesson] ?? 0) + 1;
      case ItemKind.grammar || ItemKind.particle:
        grammar[lesson] = (grammar[lesson] ?? 0) + 1;
      default:
        break;
    }
  }
  List<StudiedSheet> of(StudiedKind kind, Map<int, int> counts) => [
        for (final l in counts.keys.toList()..sort())
          (kind: kind, lesson: l, items: counts[l]!)
      ];
  return [
    ...of(StudiedKind.words, words),
    ...of(StudiedKind.grammar, grammar),
  ];
}

/// The title of [sheet] on the Sheets list: "第12課 words", "第26課 grammar".
String studiedSheetTitle(StudiedSheet sheet) =>
    '${lessonLabel(sheet.lesson)} ${sheet.kind == StudiedKind.words ? 'words' : 'grammar'}';

/// The line under [sheet]'s title: "24 words", "3 grammar points".
String studiedSheetLine(StudiedSheet sheet) {
  final n = sheet.items;
  return sheet.kind == StudiedKind.words
      ? '$n ${n == 1 ? 'word' : 'words'}'
      : '$n ${n == 1 ? 'grammar point' : 'grammar points'}';
}

/// The Sheets list: every word list and grammar lesson with its Studied toggle. It reads the
/// catalog and the studied set at open and again when a new course upload arrives, and each
/// saved toggle change updates its studied set. A tap on a row outside its switch opens that
/// lesson's sheet lesson page ([openLessonPageRoute]); the switch keeps its own tap.
class StudiedSheetsList extends StatefulWidget {
  const StudiedSheetsList({
    super.key,
    this.store,
    this.catalog,
    this.goals = const SharedGoalSource(),
    this.query = '',
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 28),
  });

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the catalog (`ItemCatalog.load`).
  final ItemCatalog? catalog;
  final GoalSource goals;

  /// Shows only the sheets whose title or line holds it, in any case.
  final String query;
  final EdgeInsets padding;

  @override
  State<StudiedSheetsList> createState() => _StudiedSheetsListState();
}

class _StudiedSheetsListState extends State<StudiedSheetsList> {
  ItemCatalog? _catalog;
  SeedLessons? _studied;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
    // A new course upload while the list is open (plan 2026-12-09-starter-tree, Task 1).
    LessonCatalog.changes.addListener(_courseChanged);
  }

  @override
  void dispose() {
    LessonCatalog.changes.removeListener(_courseChanged);
    super.dispose();
  }

  void _courseChanged() {
    if (widget.catalog == null) _load();
  }

  Future<void> _load() async {
    try {
      final catalog = widget.catalog ?? await ItemCatalog.load();
      final store = widget.store ?? await sharedJpStore();
      final studied = await studiedLessons(store);
      if (mounted) {
        setState(() {
          _catalog = catalog;
          _studied = studied;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the sheets');
      if (mounted) setState(() => _error = e);
    }
  }

  /// Counts the sheet lesson pages opened from this list ([_open]).
  int _opened = 0;

  /// Opens the sheet lesson page of [lesson] (onboarding plan 2026-12-11, Task 22). The grammar
  /// screen it opens has its own Studied toggle, which can change the studied set, so the list
  /// reads it again when the page returns.
  Future<void> _open(int lesson) async {
    await openLessonPageRoute(context, lesson,
        store: widget.store, catalog: widget.catalog);
    if (!mounted) return;
    await _load();
    if (mounted) setState(() => _opened++);
  }

  /// Keeps [_studied] current after a toggle saves, so a toggle that a search hides and shows
  /// again starts from the stored state, not the load-time one.
  void _changed(StudiedKind kind, int lesson, bool on) {
    final s = _studied;
    if (s == null || !mounted) return;
    Set<int> moved(Set<int> held) =>
        on ? {...held, lesson} : ({...held}..remove(lesson));
    final words = kind == StudiedKind.words;
    setState(() => _studied = SeedLessons(
          wordLessons: words ? moved(s.wordLessons) : s.wordLessons,
          grammarLessons: words ? s.grammarLessons : moved(s.grammarLessons),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final catalog = _catalog, studied = _studied;
    if (catalog == null || studied == null) {
      return Center(
        child: _error != null
            ? Text('Could not open the sheets.',
                style: qrText(t, color: t.inkMuted))
            : const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    final q = widget.query.toLowerCase();
    final sheets = [
      for (final s in studiedSheetsOf(catalog))
        if (q.isEmpty ||
            studiedSheetTitle(s).toLowerCase().contains(q) ||
            studiedSheetLine(s).toLowerCase().contains(q))
          s
    ];
    return ListView(
      padding: widget.padding,
      children: [
        for (final s in sheets)
          Padding(
            key: ValueKey('sheet-${s.kind.wire}-${s.lesson}'),
            padding: const EdgeInsets.only(bottom: 9),
            child: QrCard(
              key: sheetOpenKey(s.kind, s.lesson),
              onTap: () => _open(s.lesson),
              child: StudiedLessonToggle(
                // A new key after the sheet lesson page returns, so the switch shows the state
                // the page may have changed.
                key: ValueKey('sheet-toggle-$_opened'),
                kind: s.kind,
                lesson: s.lesson,
                title: studiedSheetTitle(s),
                subtitle: studiedSheetLine(s),
                initialOn: (s.kind == StudiedKind.words
                        ? studied.wordLessons
                        : studied.grammarLessons)
                    .contains(s.lesson),
                store: widget.store,
                catalog: catalog,
                goals: widget.goals,
                onChanged: (on) => _changed(s.kind, s.lesson, on),
              ),
            ),
          ),
      ],
    );
  }
}
