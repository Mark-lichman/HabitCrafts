// The Learning and Mastery rule (plan 2026-11-30, Task 3), as one pure fold over an item's own
// attempts (PIN-1). Nothing here reads a lesson number or the clock.
//
// An item moves New -> Learning -> Waiting -> Mastered (docs/learning-and-mastery-pathways.md):
//   1. Learning. A right answer without help earns one credit in its format, at most once per
//      format per local day ([creditOf] in attempt.dart). The item leaves Learning when every
//      format it has ([ItemDefLike.formats]) holds its needed credits: pick 1, hear 3, say 3,
//      write 3 ([kFormatCreditsNeeded]). A format the item does not have is skipped. A miss or
//      a help in Learning changes nothing: the item stays in review.
//   2. Waiting. The item waits for 3 surprise checks ([kChecksToMaster]). A check is a due
//      answer ([Attempt.wasDue], never early practice) inside its window ([kCheckWindows]),
//      counted from the step before it: the day Learning ended, then the day of each check. A
//      due answer before its window opens is no check and changes nothing. A right check
//      without help counts. A miss sends the item back to Learning from zero in every format.
//      A help or an unscored answer is never a miss and counts nothing.
//   3. Mastered. The third right check makes the item Mastered on that day ([masteredOn]). A
//      due miss after Mastered keeps the label and resets the checks to 0, counted again from
//      the miss; 3 new right checks fill them again. Points never go down.
//
// The fold does not keep a Mastered state from the old clears rule (the final clear 21 or more
// days after the review before it): no item reached it (plan 2026-11-30, A1), so a replay
// re-derives every item under this rule. [MasteryStatus.shaky] stays readable for a cached
// state written before the rule changed; this fold never makes an item Shaky.
//
// Unscored changes nothing. The Say-it track never counts. An attempt with a grade, source or
// template a later build writes (`Attempt.hasUnknownValue`, plan 2026-11-30, D3) changes
// nothing. Early practice on an item that is not due (PIN-14, ASK-2) earns no tick and is
// never a check; its wrong moves a New item to Learning and nothing else. An old stored
// source (`Source.keepSharp`) folds as ordinary credit (D18). Only a due answer can be a check.
// A lesson's first-run answer (`Source.lesson`) earns Learning credit as practice does, and is
// never a check, due or not. An answer in a repeated lesson (`Source.lessonRepeat`) changes
// nothing (plan 2026-12-16, Task 5, PIN-3).
//
// The numbers are constants so they can change later: the log replays.

import 'attempt.dart';

/// The rule the cached mastery states were built under. A store whose cache names another
/// rebuilds from the log on first open (`JpStore.rebuildForMasteryRule`). Change it whenever
/// the fold changes what it derives, and whenever an item gains or loses a format
/// ([ItemDefLike.formats]): the fold reads the formats, so the same log then folds to another
/// state.
///
/// `learning-mastery-2`: a word gains a hear format (item_catalog.dart, wordHearOptions)
/// (plan 2026-11-30, Task 7), so a word
/// cached as Waiting or Mastered without its hear credits rebuilds as Learning.
///
/// `learning-mastery-3`: the fold reads the lesson sources (plan 2026-12-16, Task 5). An older
/// build folded a synced lesson answer as unknown and cached no credit for it, so the first
/// open of this build replays the log and credits it.
const String kMasteryRuleVersion = 'learning-mastery-3';

/// The 3 surprise checks that make an item Mastered.
const int kChecksToMaster = 3;

/// One check window: the days after the step before it, inclusive. The check scheduler picks
/// a day inside it; this fold enforces only its earliest day, so a late check still counts.
typedef CheckWindow = ({int min, int max});

/// The window of each check (docs/learning-and-mastery-pathways.md, Mastery pathway): 2 to 5
/// days after Learning ends, then 5 to 12 after check 1, then 12 to 21 after check 2. So no
/// item reaches Mastered sooner than 19 days after it left Learning.
const List<CheckWindow> kCheckWindows = [
  (min: 2, max: 5),
  (min: 5, max: 12),
  (min: 12, max: 21),
];

/// Different probes per kind the session rotates through, before the cap at the item's probe
/// count: it asks a sentence, verb, direction or cell with no credit yet first (`nextProbe`,
/// [transferProbesNeeded]). The fold reads no transfer count.
const Map<ItemKind, int> kTransferProbes = {
  ItemKind.grammar: 3,
  ItemKind.particle: 2,
  ItemKind.conjugation: 3,
  ItemKind.pair: 2,
  ItemKind.tableRow: 2,
};

/// The three ways a card asks for an item (plan 2026-11-06, D18): type it, see it, say it.
enum ProbeMode { typed, recognition, spoken }

/// The mode of each scored template (D18), keyed on the template name. The Say-it template
/// (`say`) has none: it never counts. `sayCard` is the scored say card of every kind
/// (`kSayCardTemplate` in item_catalog.dart).
const Map<String, ProbeMode> kTemplateModes = {
  'fill': ProbeMode.typed,
  'cloze': ProbeMode.typed,
  'typed': ProbeMode.typed,
  'conjugate': ProbeMode.typed,
  'choose': ProbeMode.recognition,
  'card': ProbeMode.recognition,
  'transitive': ProbeMode.recognition,
  'intransitive': ProbeMode.recognition,
  'cell': ProbeMode.recognition,
  'spoken': ProbeMode.spoken,
  'sayCard': ProbeMode.spoken,
};

/// The mode of [template], or null for a template with none (D18).
ProbeMode? modeOfTemplate(String template) => kTemplateModes[template];

/// The prefixes of a probe that asks another probe's sentence, verb, direction or cell in a
/// different mode: `say.p0` says the sentence of `p0`, `choose.cloze` picks the particle of
/// `cloze` (plan 2026-11-06, Task 6).
const List<String> kTwinProbePrefixes = ['say.', 'choose.'];

/// What the transfer clause counts a probe as: its sentence, verb, direction or cell. A twin
/// (`say.p0`) is the probe it twins (`p0`), so one sentence asked two ways is still one
/// sentence. Any other id is itself.
String transferKeyOf(String probeId) {
  for (final prefix in kTwinProbePrefixes) {
    if (probeId.startsWith(prefix) && probeId.length > prefix.length) {
      return probeId.substring(prefix.length);
    }
  }
  return probeId;
}

/// What the rule needs to know about an item. `ItemDef` implements it.
abstract class ItemDefLike {
  String get id;
  ItemKind get kind;

  /// The number of different question templates the item's probes use.
  int get templateCount;

  /// Whether the item has a scorable production probe (typed, spoken, conjugate, build).
  bool get hasProductionProbe;

  /// The number of different probes: sentences, verbs, directions or cells, each counted once
  /// however many modes ask it ([transferKeyOf]).
  int get probeCount;

  /// The modes the item has a scored card for (D18, PIN-7).
  Set<ProbeMode> get modes;

  /// The formats the item has a scored card for (plan 2026-11-30, Task 2): Learning asks for
  /// the needed credits in each of them, and skips a format the item does not have. An item
  /// with none never leaves Learning.
  Set<AttemptFormat> get formats;
}

/// The modes of [item] with no clear among [clears], in [ProbeMode] order (PIN-7). A clear on
/// a template with no mode ([modeOfTemplate]) fills none.
List<ProbeMode> missingModes(ItemDefLike item, Iterable<ClearRef> clears) {
  final cleared = {for (final c in clears) modeOfTemplate(c.template)};
  return [
    for (final m in ProbeMode.values)
      if (item.modes.contains(m) && !cleared.contains(m)) m
  ];
}

/// The different probes the session rotates an item through ([kTransferProbes], capped at
/// the item's probe count).
int transferProbesNeeded(ItemDefLike item) {
  final need = kTransferProbes[item.kind] ?? 0;
  return need < item.probeCount ? need : item.probeCount;
}

/// New · Learning · Waiting · Mastered, plus the old rule's Shaky. `neu` because `new` is a
/// keyword.
enum MasteryStatus {
  neu,
  learning,

  /// Past Learning, waiting for its next surprise check (plan 2026-11-30, Task 3).
  waiting,
  mastered,

  /// The old rule's Shaky. This fold never makes it; a cached state from before the rule
  /// changed can still read as it until the store rebuilds (jp_store.dart).
  shaky;

  /// The status named [name]. A name this build does not know reads as [learning], so a
  /// cached state never throws.
  static MasteryStatus fromName(Object? name) => values
      .firstWhere((s) => s.name == name, orElse: () => MasteryStatus.learning);
}

/// One right answer that earned a credit in the current Learning run: its day, template,
/// production flag and probe. Its format is its template's ([format]).
class ClearRef {
  const ClearRef({
    required this.day,
    required this.template,
    required this.production,
    required this.probeId,
  });

  final int day;
  final String template;
  final bool production;
  final String probeId;

  /// The format of [template], or null for a template this build does not know.
  AttemptFormat? get format => formatOfTemplate(template);

  Map<String, dynamic> toJson() => {
        'day': day,
        'template': template,
        'production': production,
        'probeId': probeId,
      };

  factory ClearRef.fromJson(Map<String, dynamic> j) => ClearRef(
        day: j['day'] as int,
        template: j['template'] as String,
        production: j['production'] as bool,
        probeId: j['probeId'] as String,
      );

  @override
  bool operator ==(Object other) =>
      other is ClearRef &&
      other.day == day &&
      other.template == template &&
      other.production == production &&
      other.probeId == probeId;

  @override
  int get hashCode => Object.hash(day, template, production, probeId);
}

/// Per-item mastery bookkeeping. Derivable from the log; the store keeps it for speed.
class MasteryState {
  const MasteryState({
    required this.itemId,
    required this.status,
    this.credits = const [],
    this.lastScoredDay,
    this.masteredOn,
    this.shakyOn,
    this.keptReviews = 0,
    this.keptClear = 0,
    this.leftLearningOn,
    this.checks = 0,
    this.checkFrom,
  });

  /// An item with no attempt: New.
  const MasteryState.initial(this.itemId)
      : status = MasteryStatus.neu,
        credits = const [],
        lastScoredDay = null,
        masteredOn = null,
        shakyOn = null,
        keptReviews = 0,
        keptClear = 0,
        leftLearningOn = null,
        checks = 0,
        checkFrom = null;

  final String itemId;
  final MasteryStatus status;

  /// The credits of the current Learning run, oldest first: one per format per local day.
  /// Kept after the item leaves Learning, emptied when a missed check restarts it. Read the
  /// ticks per format through [ticks] and [ticksByFormat].
  final List<ClearRef> credits;

  /// The local day of the last scored review: clear, hinted, self or wrong. Unscored is excluded.
  final int? lastScoredDay;

  /// The day the item first reached Mastered. A later reset of its checks keeps it.
  final int? masteredOn;

  /// The day an old-rule state turned Shaky. This fold never sets it.
  final int? shakyOn;

  /// Due reviews of the item while Mastered, and answers with the legacy `Source.keepSharp`
  /// source, and how many of them were clear (the kept rate).
  final int keptReviews;
  final int keptClear;

  /// The day the item last left Learning; null while it is in Learning.
  final int? leftLearningOn;

  /// The right surprise checks since the item left Learning, or since a miss after Mastered
  /// reset them. 0 to [kChecksToMaster].
  final int checks;

  /// The day the next check window counts from: the day Learning ended, the day of the last
  /// right check, or the day of a miss after Mastered. Null while the item is in Learning.
  /// Never shown: a check date is a surprise.
  final int? checkFrom;

  /// The credits the item holds in [format] in the current Learning run.
  int ticks(AttemptFormat format) =>
      credits.where((c) => c.format == format).length;

  /// The credits per format in the current Learning run, for every format with at least one.
  Map<AttemptFormat, int> get ticksByFormat => {
        for (final f in AttemptFormat.values)
          if (ticks(f) > 0) f: ticks(f)
      };

  /// Whether the item waits for a surprise check: Waiting, or Mastered (an old-rule Shaky
  /// included) after a miss reset its checks. Its next review day is then never shown: a check
  /// date is a surprise.
  bool get waitsForCheck =>
      (status == MasteryStatus.waiting ||
          status == MasteryStatus.mastered ||
          status == MasteryStatus.shaky) &&
      checks < kChecksToMaster;

  /// A copy with the given fields. A nullable day is passed as a function so it can be set to
  /// null.
  MasteryState copyWith({
    MasteryStatus? status,
    List<ClearRef>? credits,
    int? lastScoredDay,
    int? masteredOn,
    int? Function()? shakyOn,
    int? keptReviews,
    int? keptClear,
    int? Function()? leftLearningOn,
    int? checks,
    int? Function()? checkFrom,
  }) =>
      MasteryState(
        itemId: itemId,
        status: status ?? this.status,
        credits: credits ?? this.credits,
        lastScoredDay: lastScoredDay ?? this.lastScoredDay,
        masteredOn: masteredOn ?? this.masteredOn,
        shakyOn: shakyOn != null ? shakyOn() : this.shakyOn,
        keptReviews: keptReviews ?? this.keptReviews,
        keptClear: keptClear ?? this.keptClear,
        leftLearningOn:
            leftLearningOn != null ? leftLearningOn() : this.leftLearningOn,
        checks: checks ?? this.checks,
        checkFrom: checkFrom != null ? checkFrom() : this.checkFrom,
      );

  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'status': status.name,
        'credits': [for (final c in credits) c.toJson()],
        'lastScoredDay': lastScoredDay,
        'masteredOn': masteredOn,
        'shakyOn': shakyOn,
        'keptReviews': keptReviews,
        'keptClear': keptClear,
        'leftLearningOn': leftLearningOn,
        'checks': checks,
        'checkFrom': checkFrom,
      };

  /// Reads [toJson]'s form. A cached state from before the rule changed reads too: a missing
  /// field takes its default, an unknown status reads as Learning, and an old field (the old
  /// rule's `clears` and `hintStreak`) is ignored. The store rebuilds such a state from the
  /// log on first open (jp_store.dart).
  factory MasteryState.fromJson(Map<String, dynamic> j) => MasteryState(
        itemId: j['itemId'] as String,
        status: MasteryStatus.fromName(j['status']),
        credits: [
          for (final c in (j['credits'] as List? ?? const []))
            ClearRef.fromJson(Map<String, dynamic>.from(c as Map)),
        ],
        lastScoredDay: j['lastScoredDay'] as int?,
        masteredOn: j['masteredOn'] as int?,
        shakyOn: j['shakyOn'] as int?,
        keptReviews: (j['keptReviews'] as int?) ?? 0,
        keptClear: (j['keptClear'] as int?) ?? 0,
        leftLearningOn: j['leftLearningOn'] as int?,
        checks: (j['checks'] as int?) ?? 0,
        checkFrom: j['checkFrom'] as int?,
      );

  @override
  bool operator ==(Object other) {
    if (other is! MasteryState) return false;
    final a = credits, b = other.credits;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return other.itemId == itemId &&
        other.status == status &&
        other.lastScoredDay == lastScoredDay &&
        other.masteredOn == masteredOn &&
        other.shakyOn == shakyOn &&
        other.keptReviews == keptReviews &&
        other.keptClear == keptClear &&
        other.leftLearningOn == leftLearningOn &&
        other.checks == checks &&
        other.checkFrom == checkFrom;
  }

  @override
  int get hashCode => Object.hash(
      itemId,
      status,
      Object.hashAll(credits),
      lastScoredDay,
      masteredOn,
      shakyOn,
      keptReviews,
      keptClear,
      leftLearningOn,
      checks,
      checkFrom);

  @override
  String toString() {
    final ticks = [
      for (final e in ticksByFormat.entries) '${e.key.name} ${e.value}'
    ].join(', ');
    return 'MasteryState($itemId ${status.name} ticks [$ticks], '
        'checks $checks, last $lastScoredDay)';
  }
}

/// Whether [credits] hold every needed credit of [item]: each format it has at its
/// [kFormatCreditsNeeded]. An item with no format never finishes.
bool learningDone(ItemDefLike item, Iterable<ClearRef> credits) {
  if (item.formats.isEmpty) return false;
  for (final f in item.formats) {
    final have = credits.where((c) => c.format == f).length;
    if (have < kFormatCreditsNeeded[f]!) return false;
  }
  return true;
}

/// The formats of [item] still short of their needed credits in [state], in [AttemptFormat]
/// order.
List<AttemptFormat> formatsShort(ItemDefLike item, MasteryState state) => [
      for (final f in AttemptFormat.values)
        if (item.formats.contains(f) &&
            state.ticks(f) < kFormatCreditsNeeded[f]!)
          f
    ];

/// The mastery state after one more attempt on the item (plan 2026-11-30, Task 3).
///
/// Pure: the result depends only on [state], [attempt] and [item]. Replaying an item's attempts
/// in order from [MasteryState.initial] gives its state (see [masteryFromAttempts]).
MasteryState masteryAfter(
    MasteryState state, Attempt attempt, ItemDefLike item) {
  if (attempt.itemId != state.itemId || item.id != state.itemId) {
    throw ArgumentError(
        'attempt for ${attempt.itemId} applied to ${state.itemId} (${item.id})');
  }
  // A grade, source or template a later build writes is no change (plan 2026-11-30, D3).
  if (attempt.hasUnknownValue) return state;
  // Nothing scored and the Say-it track leave the state as it was.
  if (attempt.grade == Grade.unscored) return state;
  if (attempt.source == Source.sayIt) return state;
  // An answer in a repeated lesson changes nothing (plan 2026-12-16, PIN-3).
  if (attempt.source == Source.lessonRepeat) return state;
  // Early practice on an item that is not due (PIN-14, ASK-2): only a wrong is recorded, and
  // a miss in Learning moves no tick, so early practice never changes the ticks or checks.
  if (attempt.source == Source.early && attempt.grade != Grade.wrong) {
    return state;
  }

  final day = attempt.localDay;
  final credit = creditOf(attempt);
  final wasMastered = state.status == MasteryStatus.mastered ||
      state.status == MasteryStatus.shaky;
  // An answer with the legacy `Source.keepSharp` source (D18) is a kept review though its
  // item is not due. It is never a check: [_check] still requires wasDue. A lesson answer is
  // no review, so it is never a kept one either (PIN-3).
  final kept = wasMastered &&
      (attempt.wasDue || attempt.source == Source.keepSharp) &&
      attempt.source != Source.early &&
      attempt.source != Source.lesson;
  final base = state.copyWith(
    lastScoredDay: day,
    keptReviews: state.keptReviews + (kept ? 1 : 0),
    keptClear:
        state.keptClear + (kept && credit == AnswerCredit.earned ? 1 : 0),
  );

  switch (state.status) {
    case MasteryStatus.neu:
    case MasteryStatus.learning:
      return _learn(
          base.copyWith(status: MasteryStatus.learning), attempt, credit, item);
    case MasteryStatus.waiting:
      return _check(base, attempt, credit, mastered: false);
    case MasteryStatus.mastered:
    case MasteryStatus.shaky:
      // A cached old-rule Shaky item was Mastered once: it folds as Mastered.
      return _check(
          base.copyWith(status: MasteryStatus.mastered), attempt, credit,
          mastered: true);
  }
}

/// Learning: a credit in the answer's format, once per format per local day. The last needed
/// credit moves the item to Waiting.
MasteryState _learn(
    MasteryState s, Attempt attempt, AnswerCredit credit, ItemDefLike item) {
  if (credit != AnswerCredit.earned) return s;
  final day = attempt.localDay;
  final format = attempt.format;
  final before = s.credits;
  if (before.any((c) => c.day == day && c.format == format)) return s;
  final credits = [
    ...before,
    ClearRef(
      day: day,
      template: attempt.template,
      production: attempt.production,
      probeId: attempt.probeId,
    ),
  ];
  if (!learningDone(item, credits)) return s.copyWith(credits: credits);
  return s.copyWith(
    status: MasteryStatus.waiting,
    credits: credits,
    leftLearningOn: () => day,
    checks: 0,
    checkFrom: () => day,
  );
}

/// Waiting or Mastered: a due answer inside its window is a surprise check.
MasteryState _check(MasteryState s, Attempt attempt, AnswerCredit credit,
    {required bool mastered}) {
  // Early practice, a lesson answer and an answer that was not due are never a check (PIN-3).
  if (!attempt.wasDue ||
      attempt.source == Source.early ||
      attempt.source == Source.lesson) {
    return s;
  }
  if (credit == AnswerCredit.none) return s;
  final day = attempt.localDay;
  if (mastered && credit == AnswerCredit.miss) {
    // A miss after Mastered keeps the label and resets the checks to 0.
    return s.copyWith(checks: 0, checkFrom: () => day);
  }
  if (s.checks >= kChecksToMaster) return s;
  final from = s.checkFrom ?? s.leftLearningOn;
  // A cached old-rule state has no window start: this answer starts the first window.
  if (from == null) return s.copyWith(checkFrom: () => day);
  if (day - from < kCheckWindows[s.checks].min) return s;
  if (credit == AnswerCredit.miss) {
    // A miss before Mastered: back to Learning from zero in every format.
    return s.copyWith(
      status: MasteryStatus.learning,
      credits: const [],
      leftLearningOn: () => null,
      checks: 0,
      checkFrom: () => null,
    );
  }
  final checks = s.checks + 1;
  if (checks < kChecksToMaster) {
    return s.copyWith(checks: checks, checkFrom: () => day);
  }
  return s.copyWith(
    status: MasteryStatus.mastered,
    masteredOn: s.masteredOn ?? day,
    checks: checks,
    checkFrom: () => day,
  );
}

/// One step an answer moved an item along its path (#319): a tick in one format toward
/// leaving Learning, or a right surprise check toward Mastered.
class AnswerProgress {
  /// A new tick in [format]; [have] is the format's ticks after the answer.
  const AnswerProgress.tick(AttemptFormat this.format, this.have) : checks = 0;

  /// A right surprise check; [checks] is the count after the answer.
  const AnswerProgress.check(this.checks)
      : format = null,
        have = 0;

  /// The format that earned the tick; null for a check.
  final AttemptFormat? format;
  final int have;
  final int checks;

  bool get isTick => format != null;

  @override
  bool operator ==(Object other) =>
      other is AnswerProgress &&
      other.format == format &&
      other.have == have &&
      other.checks == checks;

  @override
  int get hashCode => Object.hash(format, have, checks);

  @override
  String toString() => isTick
      ? 'AnswerProgress.tick(${format!.name}, $have)'
      : 'AnswerProgress.check($checks)';
}

/// What one answer moved, read off the fold's own states: [before] the answer and [after] it
/// ([masteryAfter]). Null when it moved nothing (a help, early practice, a second tick in a
/// format on one day, a miss). A check wins over a tick, as one answer can only be one. Pure.
AnswerProgress? answerProgressOf(MasteryState before, MasteryState after) {
  if (after.checks > before.checks) return AnswerProgress.check(after.checks);
  if (after.credits.length > before.credits.length) {
    final format = after.credits.last.format;
    if (format != null) return AnswerProgress.tick(format, after.ticks(format));
  }
  return null;
}

/// The state of [item] replayed from its own attempts, oldest first (PIN-1).
MasteryState masteryFromAttempts(ItemDefLike item, Iterable<Attempt> attempts) {
  var state = MasteryState.initial(item.id);
  for (final a in attempts) {
    state = masteryAfter(state, a, item);
  }
  return state;
}
