// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Writes the attempts of the free practice screens (Task 11): the speak drill, the
// conjugation drill, the verb pairs and the reference tables. One recorder per screen
// visit, so its attempts share a session id.
//
// Where an answer counts (D23, PIN-14): an item whose due day (its schedule, or its seed when
// it has no schedule yet) has arrived is a `review`. Any other item, a New one included, is
// `early`: a clear changes nothing, so a clear never pulls an item into the queue ahead of
// the daily intake, and a wrong counts and makes the item due tomorrow (PIN-14). The speak
// drill is the Say-it track and writes `sayIt`, which never moves the schedule or the
// mastery state (D4).
//
// With no store injected, a recorder writes to the app's one shared store (`sharedJpStore`),
// the same one the grammar, lesson and practice screens and the study record page use, so the
// phone holds one SQLite handle and web one web store.
//
// The screens never wait on a write and never fail because of one. A store that cannot open
// (no SQLite in a unit test, say) or a write that throws loses that attempt: the loss goes
// to reportCaught, which records it as a handled error (S4), and `record` resolves
// null so the screen can tell the learner. A failed shared open is not kept, so the next
// answer tries the open again. The writes run one after another, so two quick
// answers on one item never read the same before-state.

import 'dart:async';

import '/quiet_room/report_caught.dart';
import 'attempt.dart';
import 'fsrs.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'jp_store_sqlite.dart' show sharedJpStore;
import 'local_day.dart';
import 'scheduler.dart';

/// What a screen shows when an answer did not reach the study record (S4: the learner
/// sees it). Shared by the drills and the speak drill so a lost answer reads one way.
const String kAnswerNotSaved = 'That answer was not saved.';

/// The lookup of the catalog the signed-in account's course gives ([ItemCatalog.load]).
///
/// The default of [AttemptRecorder] only, for the course's own drill screens: a drill
/// answer is on a course item, so the write reads no ready sheet. It knows no item of the
/// learner's own sheets, so no replay may read it (`replayLookup`, lesson_builder.dart).
Future<ItemLookup> catalogLookup() async => (await ItemCatalog.load()).byId;

/// What a screen knows about one answer; [AttemptRecorder] adds the time, the due state and
/// the source.
class DrillAnswer {
  const DrillAnswer({
    required this.itemId,
    required this.probeId,
    required this.template,
    required this.grade,
    this.production = false,
    this.selfGraded = true,
    this.hintLevel = 0,
    this.revealed = false,
    this.sayIt = false,
    this.answerShown = false,
    this.atUtc,
    this.spokenClose = false,
    this.lookedAtLesson = false,
  });

  final String itemId;
  final String probeId;
  final String template;
  final Grade grade;
  final bool production;
  final bool selfGraded;
  final int hintLevel;
  final bool revealed;

  /// The spoken sentence track (D4): logged as `Source.sayIt`, never counted.
  final bool sayIt;

  /// Whether the answer was already on screen when the learner answered: a self-graded
  /// reveal, a compare after a check that could not judge, or the hint ladder's last rung.
  /// The Review session shows a Not quite card that says the card comes back after such a
  /// wrong (#390); after any other wrong the probe stays with the answer and one Next
  /// (operator ruling 2026-11-05). Not logged.
  final bool answerShown;

  /// The answer's instant; null means now.
  final DateTime? atUtc;

  /// A hinted spoken answer whose only help was an Azure `close` score (PIN-10): logged as
  /// [Attempt.spokenClose].
  final bool spokenClose;

  /// The learner opened the item's lesson ("Look at the sheet") before answering: logged as
  /// [Attempt.lookedAtLesson], help that earns nothing and is never a miss (plan 2026-11-30,
  /// Task 8).
  final bool lookedAtLesson;
}

class AttemptRecorder {
  AttemptRecorder({
    Future<JpStore> Function()? store,
    Future<ItemLookup> Function()? items,
    this.scheduler = const FsrsScheduler(),
    this.clock = const SystemClock(),
    String? sessionId,
  })  : _store = store ?? sharedJpStore,
        _items = items ?? catalogLookup,
        sessionId = sessionId ??
            'drill-${DateTime.now().toUtc().microsecondsSinceEpoch}';

  /// A recorder on [store], with [lookup] for the mastery rule. For tests and the simulator.
  factory AttemptRecorder.on(JpStore store,
          {ItemLookup? lookup, Clock clock = const SystemClock()}) =>
      AttemptRecorder(
        store: () async => store,
        items: () async => lookup ?? (_) => null,
        clock: clock,
        sessionId: 'test',
      );

  final Future<JpStore> Function() _store;
  final Future<ItemLookup> Function() _items;
  final Scheduler scheduler;
  final Clock clock;
  final String sessionId;

  Future<void> _tail = Future<void>.value();

  /// Settles once every write queued so far has landed or been lost.
  Future<void> get idle => _tail;

  /// Queues one answer. Never throws. Resolves to the attempt as logged, or to null when
  /// the write was lost: the loss has gone to [reportCaught] by then, and the
  /// screen shows the learner that the answer was not saved.
  Future<Attempt?> record(DrillAnswer answer) {
    final run = _tail.then((_) => _write(answer));
    _tail = run.then((_) {});
    return run;
  }

  /// Writes [a]. Catches every failure, so the queue after it still runs (S4: the failure
  /// is reported, never swallowed).
  Future<Attempt?> _write(DrillAnswer a) async {
    try {
      return await _writeOrThrow(a);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while logging the attempt on ${a.itemId}');
      return null;
    }
  }

  Future<Attempt> _writeOrThrow(DrillAnswer a) async {
    final store = await _store();
    final lookup = await _items();
    final at = a.atUtc ?? clock.now();
    final day = localDay(at);
    final due = (await store.srs(a.itemId))?.dueDay ??
        (await store.item(a.itemId))?.seedDueDay;
    final wasDue = due != null && due <= day;
    final outcome = await store.recordAnswer(
      Attempt(
        itemId: a.itemId,
        probeId: a.probeId,
        template: a.template,
        production: a.production,
        selfGraded: a.selfGraded,
        atUtc: at.toUtc(),
        localDay: day,
        grade: a.grade,
        rating: fsrsRatingFor(a.grade),
        hintLevel: a.hintLevel,
        revealed: a.revealed,
        wasDue: wasDue,
        source: a.sayIt
            ? Source.sayIt
            : wasDue
                ? Source.review
                : Source.early,
        sessionId: sessionId,
        spokenClose: a.spokenClose,
        lookedAtLesson: a.lookedAtLesson,
      ),
      item: lookup(a.itemId),
      scheduler: scheduler,
    );
    return outcome.attempt;
  }
}
