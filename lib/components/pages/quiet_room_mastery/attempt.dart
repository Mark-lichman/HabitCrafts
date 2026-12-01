// One answer on one probe of one mastery item, and the grade it earns (D17, D22).
//
// The attempt log is append-only and is the source of truth for the study record (D14): the
// scheduler state and the mastery state are both replays of it. Grades are the same on every
// screen:
//
// | grade    | when                                                           | FSRS rating |
// |----------|----------------------------------------------------------------|-------------|
// | clear    | right, no hint, nothing revealed (machine-checked), or Got it  | Good        |
// |          | after the reveal on a self-graded probe                        |             |
// | hinted   | right after a hint below the revealing level, a second try, a  | Hard        |
// |          | right answer after a lesson review (PIN-5), a speech `close`   |             |
// |          | (marked [Attempt.spokenClose] when no hint and no lesson       |             |
// |          | review came first: neutral for the two-hinted reset, PIN-10;   |             |
// |          | plan 2026-11-06, ASK-2)                                        |             |
// | wrong    | wrong, Missed it, a hint at or above the revealing level, a    | Again       |
// |          | reveal on a machine-checked probe, including a check that      |             |
// |          | could not score after that reveal (plan 2026-11-06, ASK-3)     |             |
// | unscored | nothing heard, an error, a cancel, before any reveal           | none        |
// | self     | the learner overrides a machine check (Got it on unverified)   | Hard        |
//
// 🚨 A HINTED ANSWER EARNS ZERO MASTERY CREDIT (PIN-3). Only `clear` counts toward the four
// clears; see [earnsMasteryCredit] and mastery_rule.dart.
//
// Unknown values (plan 2026-11-30, Task 1, D3): a grade, source or template a later build
// writes reads as an `unknown` member ([Grade.unknown], [Source.unknown],
// [AttemptTemplate.unknown]) and never throws. The raw string is kept ([Attempt.rawGrade],
// [Attempt.rawSource], [Attempt.template]) and written back unchanged. Such an attempt
// ([Attempt.hasUnknownValue]) moves neither the schedule nor the mastery state. A body field
// this build does not know is kept too ([Attempt.extra]) and written back unchanged.

import 'dart:convert';

/// The kinds of mastery item the record tracks (D1).
enum ItemKind { grammar, particle, word, conjugation, pair, tableRow }

/// The five grades of one attempt (D17), plus [unknown]: a grade a later build writes.
enum Grade {
  clear,
  hinted,
  wrong,
  unscored,
  self,

  /// A grade this build does not know; the attempt keeps the raw name ([Attempt.rawGrade]).
  unknown;

  /// The grade named [name], or [unknown] for a name no grade has. Never throws.
  static Grade fromWire(Object? name) => values
      .firstWhere((g) => g != unknown && g.name == name, orElse: () => unknown);
}

/// Where the answer was given.
///
/// [review] is a queued review (due, repair or new), [keepSharp] the weekly set of Mastered items
/// (D10), [early] an answer on an item that is not due (D23, PIN-14), and [sayIt] the spoken
/// sentence track and a vocabulary practice listen's on-device transcript verdict (plan
/// 2026-11-06, Task 5, PIN-2), which never counts toward mastery (D4). [unknown] is a source a
/// later build writes; the attempt keeps the raw name ([Attempt.rawSource]).
enum Source {
  review,
  keepSharp,
  early,
  sayIt,
  unknown;

  /// The source named [name], or [unknown] for a name no source has. Never throws.
  static Source fromWire(Object? name) => values
      .firstWhere((s) => s != unknown && s.name == name, orElse: () => unknown);
}

/// Every question template this build writes, by its wire name, plus [unknown]: a template a
/// later build writes. The attempt keeps the template as its raw string ([Attempt.template]);
/// this enum only says whether this build knows it. Grammar practice templates come from the
/// lesson data (`fill`, `choose`); the rest are item_catalog.dart's constants.
enum AttemptTemplate {
  fill,
  cloze,
  typed,
  conjugate,
  choose,
  card,
  transitive,
  intransitive,
  cell,
  spoken,
  sayCard,
  say,
  unknown;

  /// The template named [name], or [unknown] for a name this build does not write.
  static AttemptTemplate fromWire(String name) => values
      .firstWhere((t) => t != unknown && t.name == name, orElse: () => unknown);
}

/// Whether this build knows [template] ([AttemptTemplate]).
bool isKnownTemplate(String template) =>
    AttemptTemplate.fromWire(template) != AttemptTemplate.unknown;

/// What the check (or the learner, on a self-graded probe) said about the answer itself.
///
/// [none] means nothing could be scored: nothing heard, an error, a cancel. It is unscored, and
/// wrong only when the answer was already revealed or the revealing hint rung was taken (plan
/// 2026-11-06, ASK-3).
enum Outcome { right, close, wrong, none }

/// FSRS ratings (D12). Easy is never used.
const int kRatingAgain = 1;
const int kRatingHard = 2;
const int kRatingGood = 3;

/// The FSRS rating a grade logs, or null when no review is logged (unscored).
int? fsrsRatingFor(Grade grade) {
  switch (grade) {
    case Grade.clear:
      return kRatingGood;
    case Grade.hinted:
    case Grade.self:
      return kRatingHard;
    case Grade.wrong:
      return kRatingAgain;
    case Grade.unscored:
    case Grade.unknown:
      return null;
  }
}

/// Whether a grade can count toward the four clears. Hinted, self and unknown never do (PIN-3).
bool earnsMasteryCredit(Grade grade) => grade == Grade.clear;

/// Grades one answer (D17, D22, PIN-3, PIN-13).
///
/// [selfGraded] is true on a probe with no machine check (conjugation, pair, table cell, word
/// card): the learner thinks of the answer, reveals it and grades it, so [Outcome.right] is Got
/// it and [Outcome.wrong] is Missed it, and the reveal itself is expected. [hintLevel] is the
/// highest hint taken before answering; a level at or above [revealingHintLevel] showed the
/// answer, so it is wrong. On a machine-checked probe, [revealed] means "show the answer" was
/// used, which is wrong too. [secondTry] marks a right answer after an earlier answer on the
/// same probe that was wrong or showed the answer (a typed check after a wrong check, a
/// second listen on the speaking screen). [selfOverride] is the learner's Got it over a
/// check that could not score: it applies only when [outcome] is [Outcome.none]. A verified
/// right, close or wrong keeps its own grade.
Grade gradeAnswer({
  required Outcome outcome,
  required bool selfGraded,
  int hintLevel = 0,
  int? revealingHintLevel,
  bool revealed = false,
  bool secondTry = false,
  bool selfOverride = false,
}) {
  if (revealingHintLevel != null && hintLevel >= revealingHintLevel) {
    return Grade.wrong;
  }
  if (!selfGraded && revealed) return Grade.wrong;
  if (!selfGraded && selfOverride && outcome == Outcome.none) {
    return Grade.self;
  }
  switch (outcome) {
    case Outcome.none:
      return Grade.unscored;
    case Outcome.wrong:
      return Grade.wrong;
    case Outcome.close:
      return Grade.hinted;
    case Outcome.right:
      return hintLevel > 0 || secondTry ? Grade.hinted : Grade.clear;
  }
}

/// One answer, as written to the append-only log.
class Attempt {
  const Attempt({
    this.id,
    required this.itemId,
    required this.probeId,
    required this.template,
    required this.production,
    required this.selfGraded,
    required this.atUtc,
    required this.localDay,
    required this.grade,
    required this.rating,
    this.hintLevel = 0,
    this.revealed = false,
    required this.wasDue,
    required this.source,
    this.elapsedDays,
    this.rBefore,
    this.rAfter,
    this.sBefore,
    this.sAfter,
    this.durationMs = 0,
    required this.sessionId,
    this.spokenClose = false,
    this.eventId,
    this.deviceId,
    String? rawGrade,
    String? rawSource,
    this.extra = const {},
  })  : rawGrade = grade == Grade.unknown ? rawGrade : null,
        rawSource = source == Source.unknown ? rawSource : null,
        assert(grade != Grade.clear || hintLevel == 0,
            'a clear never carries a hint (PIN-3); grade it through gradeAnswer'),
        assert(!spokenClose || grade == Grade.hinted,
            'only a hinted answer can be a spoken close (PIN-10)');

  /// The log's row id, assigned by the store; null before it is written.
  final int? id;
  final String itemId;

  /// The probe answered: a sentence, a verb, a cell, a direction or a recall mode.
  final String probeId;

  /// The question template of the probe (choose, typed, spoken, reveal, a direction).
  final String template;

  /// Whether the template is a production probe (typed, spoken, conjugate, build).
  final bool production;

  /// Whether the probe has no machine check, so the learner graded it (PIN-13).
  final bool selfGraded;
  final DateTime atUtc;

  /// The local day of [atUtc] (D15), stored so a later timezone change cannot move it.
  final int localDay;
  final Grade grade;

  /// The FSRS rating logged, or null for unscored.
  final int? rating;
  final int hintLevel;
  final bool revealed;

  /// Whether the item's scheduled day had arrived when it was answered.
  final bool wasDue;
  final Source source;
  final double? elapsedDays;
  final double? rBefore;
  final double? rAfter;
  final double? sBefore;
  final double? sAfter;
  final int durationMs;
  final String sessionId;

  /// A hinted answer whose only help was an Azure `close` score on a spoken card, with no
  /// hint and no lesson review (PIN-10, D14). It earns no credit, like any hinted answer, and
  /// is neutral for the two-hinted reset, like a self answer (mastery_rule.dart). Written to
  /// the log only when true, so a record from before the mark exports byte for byte as it was.
  final bool spokenClose;

  /// The global event id (jp_event.dart), the same on every device. The store assigns it on
  /// append when it is null; a store migrated from before event ids assigned one to every row.
  final String? eventId;

  /// The device that logged the answer. The store fills it on append when the attempt has no
  /// [eventId]. A legacy attempt, logged before event ids, keeps none (jp_event.dart).
  final String? deviceId;

  /// The grade name as read, kept only when [grade] is [Grade.unknown], so the attempt writes
  /// back the later build's grade unchanged (D3).
  final String? rawGrade;

  /// The source name as read, kept only when [source] is [Source.unknown] (D3).
  final String? rawSource;

  /// The body fields this build does not know, as read: a later build may add fields to an
  /// attempt. They are kept and written back unchanged on the local store, sync and export
  /// (D3, #261), before the event fields. They never change a grade, a schedule or mastery.
  final Map<String, dynamic> extra;

  /// Every field [toJson] writes. [fromJson] keeps any other field in [extra].
  static const Set<String> knownFields = {
    'id',
    'itemId',
    'probeId',
    'template',
    'production',
    'selfGraded',
    'atUtc',
    'localDay',
    'grade',
    'rating',
    'hintLevel',
    'revealed',
    'wasDue',
    'source',
    'elapsedDays',
    'rBefore',
    'rAfter',
    'sBefore',
    'sAfter',
    'durationMs',
    'sessionId',
    'spokenClose',
    'eventId',
    'deviceId',
  };

  /// What this build knows of [template]: [AttemptTemplate.unknown] for a later build's.
  AttemptTemplate get templateKind => AttemptTemplate.fromWire(template);

  /// Whether the grade, the source or the template is one this build does not know. Such an
  /// attempt moves neither the schedule nor the mastery state (D3).
  bool get hasUnknownValue =>
      grade == Grade.unknown ||
      source == Source.unknown ||
      templateKind == AttemptTemplate.unknown;

  /// This attempt with [eventId] and [deviceId] set; a null [deviceId] marks a legacy attempt.
  Attempt withEvent({required String eventId, required String? deviceId}) =>
      Attempt.fromJson({
        ...toJson()..remove('deviceId'),
        'eventId': eventId,
        if (deviceId != null) 'deviceId': deviceId,
      });

  /// The two event fields are written only when set, after every other field. The unknown
  /// fields ([extra]) come just before them.
  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'itemId': itemId,
        'probeId': probeId,
        'template': template,
        'production': production,
        'selfGraded': selfGraded,
        'atUtc': atUtc.toUtc().toIso8601String(),
        'localDay': localDay,
        'grade': rawGrade ?? grade.name,
        'rating': rating,
        'hintLevel': hintLevel,
        'revealed': revealed,
        'wasDue': wasDue,
        'source': rawSource ?? source.name,
        'elapsedDays': elapsedDays,
        'rBefore': rBefore,
        'rAfter': rAfter,
        'sBefore': sBefore,
        'sAfter': sAfter,
        'durationMs': durationMs,
        'sessionId': sessionId,
        if (spokenClose) 'spokenClose': true,
        ...extra,
        if (eventId != null) 'eventId': eventId,
        if (deviceId != null) 'deviceId': deviceId,
      };

  /// Reads [toJson]'s form. A grade or source name this build does not know reads as its
  /// `unknown` member and keeps the raw name ([rawGrade], [rawSource]); never a throw (D3).
  /// A field this build does not know is kept in [extra] (#261).
  factory Attempt.fromJson(Map<String, dynamic> j) => Attempt(
        extra: Map.unmodifiable({
          for (final e in j.entries)
            if (!knownFields.contains(e.key)) e.key: e.value
        }),
        id: j['id'] as int?,
        itemId: j['itemId'] as String,
        probeId: j['probeId'] as String,
        template: j['template'] as String,
        production: j['production'] as bool,
        selfGraded: j['selfGraded'] as bool,
        atUtc: DateTime.parse(j['atUtc'] as String).toUtc(),
        localDay: j['localDay'] as int,
        grade: Grade.fromWire(j['grade']),
        rawGrade: j['grade'] as String,
        rating: j['rating'] as int?,
        hintLevel: (j['hintLevel'] as int?) ?? 0,
        revealed: (j['revealed'] as bool?) ?? false,
        wasDue: j['wasDue'] as bool,
        source: Source.fromWire(j['source']),
        rawSource: j['source'] as String,
        elapsedDays: (j['elapsedDays'] as num?)?.toDouble(),
        rBefore: (j['rBefore'] as num?)?.toDouble(),
        rAfter: (j['rAfter'] as num?)?.toDouble(),
        sBefore: (j['sBefore'] as num?)?.toDouble(),
        sAfter: (j['sAfter'] as num?)?.toDouble(),
        durationMs: (j['durationMs'] as int?) ?? 0,
        sessionId: j['sessionId'] as String,
        // Read only on a hinted row, so a hand-edited import cannot trip the assert.
        spokenClose:
            j['spokenClose'] == true && j['grade'] == Grade.hinted.name,
        eventId: j['eventId'] as String?,
        deviceId: j['deviceId'] as String?,
      );

  /// The fields equality compares: the answer and its row id. The event id and the device id
  /// are left out, so an answer compares equal to itself before and after the store stamps it.
  List<Object?> get _fields => [
        id,
        itemId,
        probeId,
        template,
        production,
        selfGraded,
        atUtc.toUtc(),
        localDay,
        grade,
        rating,
        hintLevel,
        revealed,
        wasDue,
        source,
        elapsedDays,
        rBefore,
        rAfter,
        sBefore,
        sAfter,
        durationMs,
        sessionId,
        spokenClose,
        rawGrade,
        rawSource,
        // Compared by content: a map compares by identity. Always present, so both
        // lists have one length and == never reads past the end of the other list.
        extra.isEmpty ? null : jsonEncode(extra),
      ];

  @override
  bool operator ==(Object other) {
    if (other is! Attempt) return false;
    final a = _fields, b = other._fields;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_fields);

  @override
  String toString() =>
      'Attempt($itemId/$probeId day $localDay ${rawGrade ?? grade.name} '
      '${rawSource ?? source.name}'
      '${wasDue ? ' due' : ''})';
}
