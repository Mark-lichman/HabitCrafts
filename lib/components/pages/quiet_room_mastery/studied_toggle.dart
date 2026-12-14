// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Studied toggle on the sheets (plan 2026-11-30, Task 13, D10, End state 14).
//
// Each word list and each grammar lesson has a Studied toggle. A change writes one `studied`
// event (studied.dart `setStudied`), so it syncs and the next daily lesson reads it: an item on
// a studied lesson is met, and the lesson takes it straight to practice. An item on no studied
// lesson is new, and opens with a teach card.
//
// The toggle says what it moved ([studiedMove], [studiedMoveNotice]): the untouched items whose
// "met" changed, goal items first. "3 goal words move from new to practice." An item already in
// Learning, waiting or Mastered moves nowhere: a studied change never touches its progress. A
// word that a word on another studied lesson already meets (same hiragana and meaning) does not
// move either.
//
// [StudiedLessonToggle] is the toggle of one lesson: the lesson page, the grammar screen and the
// Sheets list ([StudiedSheetsList], on the Library's Sheets tab) show it. A Sheets row opens
// its lesson's page on a tap outside the switch (onboarding plan 2026-12-11, Task 22). The goal items come
// from the shared goal source by default (`SharedGoalSource`, goal_source.dart): the signed-in
// learner's goal store, or no goals when signed out.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/lesson_catalog.dart' show LessonCatalog;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart' show QrCard, qrText;
import 'attempt.dart' show ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'lesson_page_widget.dart' show openLessonPageRoute;
import 'mastery_rule.dart' show MasteryStatus;
import 'seed.dart' show SeedLessons;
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

/// The key of the Sheets row of [lesson] of [kind], whose tap opens the lesson page:
/// `sheet-open-words-12`.
ValueKey<String> sheetOpenKey(StudiedKind kind, int lesson) =>
    ValueKey('sheet-open-${kind.wire}-$lesson');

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
/// ([metItems]) differs between the two sets. [goalIds] marks the goal items. Pure.
StudiedMove studiedMove({
  required Iterable<ItemDef> items,
  required SeedLessons before,
  required SeedLessons after,
  required Map<String, MasteryStatus> statuses,
  Set<String> goalIds = const {},
}) {
  final all = items.toList();
  final metBefore = metItems(all, before);
  final metAfter = metItems(all, after);
  final goal = <ItemDef>[];
  final other = <ItemDef>[];
  var toPractice = true;
  for (final i in all) {
    final was = metBefore.contains(i.id);
    final now = metAfter.contains(i.id);
    if (was == now) continue;
    if ((statuses[i.id] ?? MasteryStatus.neu) != MasteryStatus.neu) continue;
    toPractice = now;
    (goalIds.contains(i.id) ? goal : other).add(i);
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
/// lesson's page ([openLessonPageRoute]); the switch keeps its own tap.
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

  /// Counts the lesson pages opened from this list ([_open]).
  int _opened = 0;

  /// Opens the page of [lesson] (onboarding plan 2026-12-11, Task 22). Its own Studied toggles
  /// can change the studied set, so the list reads it again when the page returns.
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
                // A new key after the lesson page returns, so the switch shows the state the
                // page may have changed.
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
