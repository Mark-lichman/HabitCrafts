// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The lesson session route (plan 2026-12-16-lessons-and-learning-tree, Task 11, D12,
// End state 15). `/quietRoomLessonSession?lesson=<lesson id>` opens one lesson, such as
// `L02.1`. The home lesson card's Start lesson opens it (Task 13), and so does the sheet lesson
// page's Start lesson (plan 2026-12-19-navigation-and-journeys, Task 4), through
// [openLessonSession]. A lesson pill on a goal's Little tree opens the sheet lesson page (Task
// 5 of that plan; plan 2026-12-26, Task 2.2).
//
// The page reads the course's lessons itself (`courseLessonSheets`), so a link or a web
// reload lands on the same lesson. A lesson id the course does not hold says so (S4).
//
// * The session runs in [LessonSessionScreen], which sets the live tree panel beside it at
//   the wide breakpoint and behind the tree button below it (session_layout.dart). The page
//   hosts it in QrStudyScaffold with `maxWidth: double.infinity`: the scaffold's reading
//   column would cap the width, and the wide arm would never show.
// * At the run's end the page shows What grew (lesson_end_widget.dart), with the lesson
//   pill's fill before and after the run. The goals load after that, and the lesson's skill
//   and goal then show their growth (`lessonSkillGrowthOf`, plan
//   2026-12-30-lesson-end-and-fixes, Task 4.1, #675). Do it again starts a new run, which is
//   a repeat once the first run has ended. See your Little tree shows the main goal's Little
//   tree (goal_tree_widget.dart, plan 2026-12-26, Task 3.1), or the Goals tab with no active goal,
//   see `_seeTree`: a session marked as opened from a tree (`from=tree`) pops back to that
//   tree. Since a pill opens the sheet lesson page (Task 5), no in-app tap sets the marker,
//   and a link or a web reload with it still reaches this arm. Any other session under the
//   router pushes the goal tree route over the screen beneath it, so Back returns to that
//   screen, such as Today.
// * A lesson on the learner's own sheet plays the sheet's cached role voices, and device
//   speech for a line with none (role_audio.dart, plan 2026-12-16-sheet-upload-and-extraction,
//   Task 6, D6). A course lesson keeps device speech.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrStudyScaffold;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/probe_widgets.dart' show SpeakText;
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/quiet_room/course_source_firebase.dart' show signedInUid;
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/goal_linking_widget.dart'
    show SheetGoalLinks, kGoalLinksReadReason;
import '../tree/learning_tree.dart' show LessonPill;
import '../tree/session_layout.dart' show LessonSessionScreen;
import '../goals/goal_source.dart' show GoalSource, sharedGoalSource;
import '../goals/goal_tree_widget.dart'
    show GoalTreeWidget, goalTreeParams, mainGoalIdOf, mainGoalTreeScreen;
import 'lesson_builder.dart'
    show courseItemLookup, courseLessonSheets, lookupWithOwnSheets;
import 'lesson_end_widget.dart';
import 'lesson_model.dart';
import 'lesson_session_widget.dart' show LessonPictureBuilder, LessonRun;
import 'role_audio.dart' show lessonSpeak;

/// The route's query parameter that names the lesson.
const String kLessonParam = 'lesson';

/// The route's query parameter that names the screen that opened the session.
const String kLessonFromParam = 'from';

/// [kLessonFromParam]'s value when the session was opened from a tree. No in-app tap sets it
/// since Task 5, so only a link or a web reload carries it.
const String kLessonFromTree = 'tree';

/// Whether [from], the route's [kLessonFromParam] value, names a tree.
bool lessonFromTree(String? from) => from == kLessonFromTree;

/// The line before the reason when the lesson does not open.
const String kLessonNotOpened = 'Could not open the lesson:';

/// The lesson [id] in [sheets] with its sheet, or null when no sheet holds it.
(Lesson, LessonSheet)? findLesson(Iterable<LessonSheet> sheets, String id) {
  for (final s in sheets) {
    for (final l in s.lessons) {
      if (l.id == id) return (l, s);
    }
  }
  return null;
}

/// Opens the session of lesson [lessonId]. The future completes when the session is popped.
/// Under the router, See your Little tree pops the session, so the future completes and the caller
/// may await it and reread. A session with no tree marker then pushes the main goal's Little
/// tree over the caller. A session with nothing beneath, as after a web reload, has no caller
/// to complete.
///
/// Under the app's router it pushes the lesson session route, so the web address names the
/// lesson. With no router, as in a widget test, it pushes [LessonSessionPage] with what the
/// caller already holds.
///
/// A caller on a tree may pass [fromTree], so See your Little tree pops back to it and this future
/// completes (see [LessonSessionPage.fromTree]).
Future<void> openLessonSession(
  BuildContext context,
  String lessonId, {
  bool fromTree = false,
  JpStore? store,
  List<LessonSheet>? sheets,
  ItemLookup? lookup,
  Clock clock = const SystemClock(),
}) async {
  if (GoRouter.maybeOf(context) != null) {
    await context
        .pushNamed<void>(LessonSessionPage.routeName, queryParameters: {
      kLessonParam: lessonId,
      if (fromTree) kLessonFromParam: kLessonFromTree,
    });
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => LessonSessionPage(
      lessonId: lessonId,
      fromTree: fromTree,
      store: store,
      sheets: sheets,
      lookup: lookup,
      clock: clock,
    ),
  ));
}

/// One lesson's session, then What grew. See the file comment.
class LessonSessionPage extends StatefulWidget {
  const LessonSessionPage({
    super.key,
    required this.lessonId,
    this.fromTree = false,
    this.store,
    this.sheets,
    this.lookup,
    this.goals,
    this.loadSheetGoals,
    this.clock = const SystemClock(),
    this.speak,
    this.picture,
  });

  static String routeName = 'quietRoomLessonSession';
  static String routePath = '/quietRoomLessonSession';

  /// The lesson's id, such as `L02.1`.
  final String lessonId;

  /// Whether this session was opened from a tree, so that tree waits beneath it.
  /// See your Little tree then pops back to it. The pop completes the push that
  /// [openLessonSession] awaits, and the tree rereads the record. The router completes a
  /// push only on a pop: a `go` to the goal tree route would keep the old tree's State with
  /// the fill from before the lesson.
  final bool fromTree;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Null reads the course's lessons (`courseLessonSheets`).
  final List<LessonSheet>? sheets;

  /// Null loads the shipped catalog, or none for an account with no course
  /// (`courseItemLookup`). Either way the items of the learner's own ready sheets follow
  /// (`lookupWithOwnSheets`).
  final ItemLookup? lookup;

  /// Null uses the app's shared goal source (`sharedGoalSource`).
  final GoalSource? goals;

  /// Reads each own sheet's linked small goal ids (`SheetGoalLinks.bySheet`). Null reads the
  /// signed-in account's, or none signed out.
  final Future<Map<String, Set<String>>> Function()? loadSheetGoals;
  final Clock clock;

  /// Passed on to the session. Null uses the session's own.
  final SpeakText? speak;
  final LessonPictureBuilder? picture;

  @override
  State<LessonSessionPage> createState() => _LessonSessionPageState();
}

class _LessonSessionPageState extends State<LessonSessionPage> {
  JpStore? _store;
  List<LessonSheet>? _sheets;
  ItemLookup? _lookup;
  Lesson? _lesson;
  LessonSheet? _sheet;
  Object? _error;

  /// The voice of a lesson on the learner's own sheet: its cached role voices
  /// (role_audio.dart, `lessonSpeak`). Null keeps the session's device speech.
  SpeakText? _roleSpeak;

  /// The record before the run on screen; null until it is read, or when the read failed.
  LessonReading? _before;

  /// The record after the finished run; null while none has finished, or when the read failed.
  LessonReading? _after;

  /// The finished run and the pill after it, while What grew shows.
  (LessonRun, LessonPill)? _end;

  /// The growth of the lesson's skill and goal; null until the goals load after the run, and
  /// for a lesson in no skill.
  LessonSkillGrowth? _growth;

  /// Bumped per run, so Do it again starts a fresh session.
  int _runs = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final store = _store = widget.store ?? await sharedJpStore();
      final sheets = _sheets = widget.sheets ?? await courseLessonSheets();
      // The learner's own sheets add their items, so an answer on one folds (ownSheetItems).
      // An account whose only material is its own ready sheets has no course catalog, so
      // the course lookup knows no item (courseItemLookup).
      _lookup = lookupWithOwnSheets(
          widget.lookup ?? await courseItemLookup(), sheets);
      final found = findLesson(sheets, widget.lessonId);
      if (found == null) {
        throw StateError('no lesson ${widget.lessonId} in your course');
      }
      final before = await _read(store, found.$1);
      if (!mounted) return;
      setState(() {
        _lesson = found.$1;
        _sheet = found.$2;
        _before = before;
        if (widget.speak == null) _roleSpeak = lessonSpeak(found.$1, found.$2);
      });
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while opening the lesson session of ${widget.lessonId}');
      if (mounted) setState(() => _error = e);
    }
  }

  /// The record now, with [lesson]'s pill, or null when the store could not be read
  /// (reported).
  Future<LessonReading?> _read(JpStore store, Lesson lesson) async {
    try {
      final lookup = _lookup!;
      final mastery = await store.allMastery();
      return (
        pill: lessonPillOf(
          lesson: lesson,
          mastery: mastery,
          formatsOf: (id) => lookup(id)?.formats,
          lessonsDone: await store.lessonsDone(),
        ),
        mastery: mastery,
      );
    } catch (e, s) {
      reportCaught(e, s, reason: 'while reading the pill of ${lesson.id}');
      return null;
    }
  }

  /// Shows What grew. A store that cannot be read after the run (reported) shows the pill
  /// as it was before the run, else as read with no state, so the end never stays blank. It
  /// then shows no skill and no goal. The goals may come from the network, so the skill and
  /// goal fill in when they load.
  Future<void> _onFinished(LessonRun run) async {
    final lookup = _lookup!;
    final before = _before;
    final after = await _read(_store!, run.lesson);
    final pill = after?.pill ??
        before?.pill ??
        lessonPillOf(
            lesson: run.lesson,
            mastery: const {},
            formatsOf: (id) => lookup(id)?.formats);
    if (!mounted) return;
    setState(() {
      _after = after;
      _end = (run, pill);
    });
    if (after == null) return;
    final growth = await _growthOf(run.lesson, before, after);
    // Do it again may have left this end while the goals loaded.
    if (!mounted || _end?.$1 != run) return;
    setState(() => _growth = growth);
  }

  /// The growth of [lesson]'s skill and goal between the records [before] and [after], or
  /// null for a lesson in no skill, or when the goals could not be read (reported).
  Future<LessonSkillGrowth?> _growthOf(
      Lesson lesson, LessonReading? before, LessonReading after) async {
    try {
      final goals = await (widget.goals ?? sharedGoalSource()).load();
      if (goals.isEmpty) return null;
      return lessonSkillGrowthOf(
        lesson: lesson,
        goals: goals,
        sheets: _sheets!,
        before: before?.mastery,
        after: after.mastery,
        // Only an own sheet has goal links: they place its sheet skill on a goal.
        sheetGoals: _sheet!.own ? await _sheetGoals() : const {},
      );
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while reading the skill and goal of ${lesson.id}');
      return null;
    }
  }

  /// The goal links of the learner's own sheets, or none when the read fails (reported).
  Future<Map<String, Set<String>>> _sheetGoals() async {
    try {
      final given = widget.loadSheetGoals;
      if (given != null) return await given();
      final uid = signedInUid();
      if (uid == null) return const {};
      return await SheetGoalLinks.firebase(uid).bySheet();
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalLinksReadReason);
      return const {};
    }
  }

  void _again() => setState(() {
        _before = _after ?? _before;
        _after = null;
        _end = null;
        _growth = null;
        _runs++;
      });

  /// See your Little tree: the main goal's Little tree (plan 2026-12-26, Task 3.1), or the Goals
  /// tab with no active goal ([mainGoalIdOf], [goalTreeParams]). A session opened from a tree
  /// pops back to it ([LessonSessionPage.fromTree]). Under the router, a session from another
  /// caller, such as Today's lesson card, pops itself and pushes the goal tree route over the
  /// screen beneath. That screen stays on the stack, so Back returns to it, and the pop
  /// completes its await so it reads itself again. With nothing beneath, as after a web
  /// reload, it goes to the goal tree route. The tree reads the record as it starts.
  Future<void> _seeTree() async {
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final back = router?.canPop() ?? navigator.canPop();
    if (widget.fromTree && back) {
      router != null ? router.pop() : navigator.pop();
      return;
    }
    final goalId = await mainGoalIdOf(goals: widget.goals);
    if (!mounted) return;
    final params = goalTreeParams(goalId);
    if (router != null) {
      if (back) {
        router.pop();
        unawaited(router.pushNamed<void>(GoalTreeWidget.routeName,
            queryParameters: params));
      } else {
        context.goNamed(GoalTreeWidget.routeName, queryParameters: params);
      }
      return;
    }
    final sheets = _sheets;
    unawaited(navigator.pushReplacement(MaterialPageRoute<void>(
      builder: (_) => mainGoalTreeScreen(goalId,
          goals: widget.goals,
          store: _store,
          loadSheets: sheets == null ? null : () async => sheets,
          clock: widget.clock),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    final end = _end;
    final Widget body;
    if (lesson == null) {
      body = qrLoadingOr(context, _error, kLessonNotOpened);
    } else if (end != null) {
      body = LessonEndWidget(
        run: end.$1,
        pill: end.$2,
        pillBefore: _before?.pill,
        growth: _growth,
        onAgain: _again,
        onSeeTree: () => unawaited(_seeTree()),
      );
    } else {
      body = LessonSessionScreen(
        key: ValueKey('lesson-run $_runs'),
        lesson: lesson,
        sheet: _sheet,
        store: _store!,
        lookup: _lookup!,
        clock: widget.clock,
        speak: widget.speak ?? _roleSpeak,
        picture: widget.picture,
        onFinished: (run) => unawaited(_onFinished(run)),
      );
    }
    // The session layout needs the full width for its wide arm (session_layout.dart).
    return QrStudyScaffold(maxWidth: double.infinity, child: body);
  }
}
