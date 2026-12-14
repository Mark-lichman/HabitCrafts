// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The lesson path (plan 2026-11-02, Task 26, End states 1 and 9). One vertical list in place
// of the screens' number strips. It lists the lessons the course really has
// ([courseLessonNumbers], onboarding plan 2026-12-11, Task 22), never a fixed range:
//   * the grammar lessons, 第26課 and up whatever the highest number, each row with its title,
//     what it holds ("4 grammar points · 48 words") and the counts over its items
//     ([lessonCountsLabel]) where the strips showed nothing or a Done mark. Each count is of
//     the items' own states (PIN-1), never the lesson number;
//   * the current lesson as the one loud row: the last grammar lesson opened, on the grammar
//     screen or from this path (the store's latest `last_lesson` event, speak_lesson_events.dart),
//     else the first lesson on the path with an item not yet Mastered, else the first grammar
//     lesson ([currentLessonOf]);
//   * a Words-only section for the lessons up to 第25課: word sheets and no grammar. A starter
//     lesson (0 and below) reads through [lessonLabel]. A lesson the course names with no sheet
//     keeps its row and says so. A section with no lesson shows no heading.
// A tap opens the lesson page (lesson_page_widget.dart). The path reads the record again
// when the page returns, so its counts follow the answers given there. Opening a grammar
// lesson's page makes it the current lesson: the tap writes a `last_lesson` event, so the loud
// row follows the learner on every device (operator ruling ASK-11, 2026-11-05; plan 2026-11-19,
// Task 13, PIN-16).
//
// [lessonPathOf] is the pure read the path shows. The path is the Lessons tab of the home
// (quiet_room_japanese_widget.dart), the Library's Lessons link opens it, and it has its own
// route in `nav.dart`.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lesson_catalog.dart' show LessonCatalog;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/report_caught.dart';
import '../quiet_room_grammar/jp_study_kit.dart';
import 'attempt.dart' show ItemKind;
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'lesson_page_widget.dart';
import 'local_day.dart';
import 'mastery_rule.dart';
import 'review_page.dart' show qrLoadingOr;
import 'session_widget.dart' show SessionProbeBuilder;
import 'speak_lesson_events.dart'
    show readLastGrammarLesson, rememberLastGrammarLesson;
import 'topic_index.dart';
import 'topic_page_widget.dart' show TopicPill;

/// The first lesson of the grammar section. The course's lessons from here up are its grammar
/// lessons, whatever their number.
const int kPathFirstGrammarLesson = 26;

/// The last lesson of the Words-only section. The course's lessons up to here, starter lessons
/// (0 and below) too, are its Words-only lessons.
const int kPathLastWordsLesson = kPathFirstGrammarLesson - 1;

/// The lesson titles of the grammar file [grammar], by lesson number. Pure.
Map<int, String> lessonTitlesOf(Map<String, dynamic> grammar) {
  final titles = <int, String>{};
  for (final l in (grammar['grammar'] as List? ?? const [])) {
    final m = l as Map;
    final title = m['title'] as String?;
    if (m['lesson'] is int && title != null && title.isNotEmpty) {
      titles[m['lesson'] as int] = title;
    }
  }
  return titles;
}

/// The lessons the course has, in order: each lesson of [wordLessons] (the lessons with a word
/// or a grammar point), each lesson of the grammar file [grammar], and each lesson the course
/// names with no usable sheet ([missingLessons], `JpLessonsDoc.missingLessons`). The lesson
/// path and the Library's Lessons tab both list these. Pure.
List<int> courseLessonNumbers({
  required Iterable<int> wordLessons,
  required Map<String, dynamic> grammar,
  Iterable<int> missingLessons = const [],
}) {
  final all = <int>{...wordLessons, ...missingLessons};
  for (final l in (grammar['grammar'] as List? ?? const [])) {
    final lesson = (l as Map)['lesson'];
    if (lesson is int) all.add(lesson);
  }
  return all.toList()..sort();
}

/// The path's title.
const String kLessonsTitle = 'Lessons';

/// The heading over the course's lessons from 第26課 up.
const String kPathGrammarHeading = 'Grammar lessons';

/// The heading over the course's lessons up to 第25課.
const String kWordsOnlyHeading = 'Words only';

/// The line under the Words-only heading.
const String kWordsOnlyLine = 'Word sheets with no grammar.';

/// The loud row's label.
const String kCurrentLessonLabel = 'CURRENT LESSON';

/// "4 grammar points · 48 words": what the lesson holds. A lesson with no word sheet says so.
String lessonHoldsLine(int points, int words) {
  final p = points == 1 ? '1 grammar point' : '$points grammar points';
  final w = words == 0 ? null : (words == 1 ? '1 word' : '$words words');
  if (points == 0) return w ?? 'No word sheet';
  return '$p · ${w ?? 'no word sheet'}';
}

/// One row of the path.
class LessonPathRow {
  const LessonPathRow({
    required this.lesson,
    required this.title,
    required this.points,
    required this.words,
    required this.counts,
    required this.pill,
  });

  final int lesson;

  /// The lesson's own title from the grammar file; null for a words-only lesson.
  final String? title;
  final int points;
  final int words;

  /// Over the grammar points and the words together.
  final TopicCounts counts;
  final MasteryStatus pill;

  bool get isEmpty => points + words == 0;
  String get holds => lessonHoldsLine(points, words);

  /// The counts, or nothing for a lesson that holds no items.
  String? get countsLine => isEmpty ? null : lessonCountsLabel(counts);
}

/// What the path shows.
class LessonPath {
  const LessonPath(
      {required this.grammar, required this.wordsOnly, required this.current});

  /// The course's lessons from 第26課 up, in lesson order.
  final List<LessonPathRow> grammar;

  /// The course's lessons up to 第25課, starter lessons first, in lesson order.
  final List<LessonPathRow> wordsOnly;

  /// The loud row's lesson.
  final int current;
}

/// The current lesson: [lastLesson] when it is on the path's grammar lessons, else the first
/// of them with an item not yet Mastered, else the first of them.
int currentLessonOf(List<LessonPathRow> grammar, int? lastLesson) {
  if (lastLesson != null && grammar.any((r) => r.lesson == lastLesson)) {
    return lastLesson;
  }
  for (final r in grammar) {
    if (!r.isEmpty && r.counts.mastered < r.counts.total) return r.lesson;
  }
  return grammar.isEmpty ? kPathFirstGrammarLesson : grammar.first.lesson;
}

/// The path over [index] and the grammar file [grammar]: the course's own lessons
/// ([courseLessonNumbers]), split at [kPathFirstGrammarLesson]. [missingLessons] are the
/// lessons the course names with no usable sheet, which keep a row. [lastLesson] is the last
/// grammar lesson opened (`readLastGrammarLesson`). Pure.
LessonPath lessonPathOf(TopicIndex index, Map<String, dynamic> grammar,
    {int? lastLesson, Iterable<int> missingLessons = const []}) {
  final titles = lessonTitlesOf(grammar);
  final points = <int, List<String>>{};
  final words = <int, List<String>>{};
  for (final i in index.catalog.items) {
    final lesson = i.lesson;
    if (lesson == null) continue;
    if (i.kind == ItemKind.grammar) (points[lesson] ??= []).add(i.id);
    if (i.kind == ItemKind.word) (words[lesson] ??= []).add(i.id);
  }
  LessonPathRow row(int lesson) {
    final p = points[lesson] ?? const <String>[];
    final w = words[lesson] ?? const <String>[];
    final ids = [...p, ...w];
    return LessonPathRow(
      lesson: lesson,
      title: titles[lesson],
      points: p.length,
      words: w.length,
      counts: index.topic('lesson.$lesson', lessonLabel(lesson), ids).counts,
      pill: rollUp([for (final id in ids) index.statusOf(id)]),
    );
  }

  final lessons = courseLessonNumbers(
      wordLessons: [...points.keys, ...words.keys],
      grammar: grammar,
      missingLessons: missingLessons);
  final grammarRows = [
    for (final l in lessons)
      if (l >= kPathFirstGrammarLesson) row(l)
  ];
  return LessonPath(
    grammar: List.unmodifiable(grammarRows),
    wordsOnly: List.unmodifiable([
      for (final l in lessons)
        if (l <= kPathLastWordsLesson) row(l)
    ]),
    current: currentLessonOf(grammarRows, lastLesson),
  );
}

class LessonsPathWidget extends StatefulWidget {
  const LessonsPathWidget({
    super.key,
    this.store,
    this.catalog,
    this.grammar,
    this.clock = const SystemClock(),
    this.probeBuilder,
    this.showBack = true,
    this.missingLessons,
  });

  static String routeName = 'quietRoomLessons';
  static String routePath = '/quietRoomLessons';

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null loads the shipped catalog.
  final ItemCatalog? catalog;

  /// Null loads the shipped grammar file.
  final Map<String, dynamic>? grammar;
  final Clock clock;

  /// Passed to the lesson page for its review.
  final SessionProbeBuilder? probeBuilder;

  /// False when the path is a tab with no page under it.
  final bool showBack;

  /// The lessons the course names with no usable sheet. Null reads them from the course
  /// (`LessonCatalog.lessons`, the same read the Library uses) when no [catalog] was injected,
  /// else takes none: an injected catalog comes with its own list.
  final List<int>? missingLessons;

  @override
  State<LessonsPathWidget> createState() => _LessonsPathWidgetState();
}

class _LessonsPathWidgetState extends State<LessonsPathWidget> {
  JpStore? _store;
  ItemCatalog? _catalog;
  LessonPath? _path;
  Object? _error;

  /// Bumped per load, so only the latest load lands.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final catalog = _catalog ??= widget.catalog ?? await ItemCatalog.load();
      final grammar = widget.grammar ?? await JpGrammarData.load();
      final index = await TopicIndex.load(
          store: store,
          catalog: catalog,
          grammar: grammar,
          today: widget.clock.today());
      final last = await readLastGrammarLesson(store);
      final missing = widget.missingLessons ??
          (widget.catalog == null
              ? (await LessonCatalog.lessons()).missingLessons
              : const <int>[]);
      final path = lessonPathOf(index, grammar,
          lastLesson: last, missingLessons: missing);
      if (mounted && load == _loads) {
        setState(() {
          _path = path;
          _error = null;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the lessons path');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// The lesson page: by route name under the app's router when no store was injected, else
  /// as a plain page over the same store and clock ([openLessonPageRoute]).
  Future<void> _open(int lesson) async {
    if (lesson >= kPathFirstGrammarLesson) {
      final store = _store ??= widget.store ?? await sharedJpStore();
      // A failed write is reported and the lesson still opens, as on the grammar screen (S4).
      try {
        await rememberLastGrammarLesson(store, lesson);
      } catch (e, st) {
        reportCaught(e, st, reason: 'while remembering the last lesson');
      }
    }
    if (!mounted) return;
    await openLessonPageRoute(context, lesson,
        store: widget.store,
        catalog: widget.catalog,
        grammar: widget.grammar,
        clock: widget.clock,
        probeBuilder: widget.probeBuilder);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    if (path == null) {
      return QrStudyScaffold(
          showBack: widget.showBack,
          child: qrLoadingOr(context, _error, 'Could not open the lessons:'));
    }
    final t = QuietRoomTokens.of(context);
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 4),
          child: Text(text,
              style: qrText(t,
                  size: 13, weight: FontWeight.w600, color: t.inkStrong)),
        );
    final rows = <Widget Function()>[
      () => Text(kLessonsTitle, style: qrTitle(t, size: 28)),
      // A section the course has no lesson for shows no heading.
      if (path.grammar.isNotEmpty) () => heading(kPathGrammarHeading),
      for (final r in path.grammar)
        r.lesson == path.current
            ? () => _CurrentLessonRow(row: r, onTap: () => _open(r.lesson))
            : () => _PathRow(row: r, onTap: () => _open(r.lesson)),
      if (path.wordsOnly.isNotEmpty) ...[
        () => heading(kWordsOnlyHeading),
        () => Text(kWordsOnlyLine,
            style: qrText(t, size: 13.5, color: t.inkMuted)),
      ],
      for (final r in path.wordsOnly)
        () => _PathRow(row: r, onTap: () => _open(r.lesson)),
    ];
    return QrStudyScaffold(
      showBack: widget.showBack,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        itemCount: rows.length,
        itemBuilder: (_, i) => rows[i](),
      ),
    );
  }
}

/// A quiet row: 第N課, the title, what it holds, its counts and its pill.
class _PathRow extends StatelessWidget {
  const _PathRow({required this.row, required this.onTap});

  final LessonPathRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final counts = row.countsLine;
    return InkWell(
      key: ValueKey('path-${row.lesson}'),
      onTap: onTap,
      child: Container(
        constraints:
            const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration:
            BoxDecoration(border: Border(bottom: BorderSide(color: t.border))),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    [
                      lessonLabel(row.lesson),
                      if (row.title != null) row.title!,
                    ].join('  '),
                    style: qrText(t,
                        size: 16, weight: FontWeight.w600, color: t.inkStrong)),
                const SizedBox(height: 2),
                Text(row.holds, style: qrText(t, size: 13, color: t.inkMuted)),
                if (counts != null)
                  Text(counts, style: qrText(t, size: 13, color: t.ink)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (!row.isEmpty) TopicPill(status: row.pill),
        ]),
      ),
    );
  }
}

/// The loud row: the current lesson on the hero fill.
class _CurrentLessonRow extends StatelessWidget {
  const _CurrentLessonRow({required this.row, required this.onTap});

  final LessonPathRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final counts = row.countsLine;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('path-current'),
          borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusMd),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: t.heroFill,
              borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusMd),
            ),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kCurrentLessonLabel,
                    style: qrText(t,
                            size: 11,
                            weight: FontWeight.w600,
                            color: t.heroInkMuted)
                        .copyWith(letterSpacing: 11 * 0.08)),
                const SizedBox(height: 8),
                Text(lessonLabel(row.lesson),
                    style: qrTitle(t, size: 28).copyWith(color: t.heroInk)),
                if (row.title != null) ...[
                  const SizedBox(height: 4),
                  Text(row.title!,
                      style: qrText(t, size: 15, color: t.heroInk)),
                ],
                const SizedBox(height: 14),
                Text(row.holds,
                    style: qrText(t, size: 13, color: t.heroInkMuted)),
                Row(children: [
                  if (counts != null)
                    Expanded(
                      child: Text(counts,
                          style: qrText(t, size: 13, color: t.heroInk)),
                    )
                  else
                    const Spacer(),
                  Icon(Icons.arrow_forward, size: 20, color: t.heroInk),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
