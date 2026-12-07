// Tests for the grades (D17, D22) and the Learning and Mastery fold (plan 2026-11-30, Task 3,
// End states 2 and 3): per-format ticks in Learning, then 3 surprise checks in their windows.
// Every case is an attempt list replayed through `masteryAfter`, so each clause of the rule
// is pinned by history alone (PIN-1).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart'
    show
        kCellTemplate,
        kConjugateTemplate,
        kPairToIntransitive,
        kPairToTransitive,
        kSayCardTemplate,
        kSayItTemplate;
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';

class _Item implements ItemDefLike {
  const _Item(this.id, this.kind,
      {this.templateCount = 1,
      this.hasProductionProbe = false,
      this.probeCount = 1,
      this.formats = const {AttemptFormat.write}});
  @override
  final String id;
  @override
  final ItemKind kind;
  @override
  final int templateCount;
  @override
  final bool hasProductionProbe;
  @override
  final int probeCount;
  // The modes of the old rule: the fold reads formats only.
  @override
  Set<ProbeMode> get modes => const {};
  @override
  final Set<AttemptFormat> formats;
}

// One template per format: write, pick, say, hear.
const String tWrite = 'cloze';
const String tPick = 'choose';
const String tSay = kSayCardTemplate;
const String tHear = 'hear';

const Map<AttemptFormat, String> templateOf = {
  AttemptFormat.write: tWrite,
  AttemptFormat.pick: tPick,
  AttemptFormat.say: tSay,
  AttemptFormat.hear: tHear,
};

// A particle with one cloze: write only.
const particle = _Item('mari.particle.14', ItemKind.particle);
// A word with every format.
const word = _Item('L30_02', ItemKind.word,
    templateCount: 4,
    hasProductionProbe: true,
    probeCount: 4,
    formats: {
      AttemptFormat.pick,
      AttemptFormat.hear,
      AttemptFormat.say,
      AttemptFormat.write
    });
// A pair asked by picking only.
const pickOnly = _Item('s02_pairs_mari.1.1', ItemKind.pair,
    templateCount: 2, probeCount: 2, formats: {AttemptFormat.pick});
// An item with no scored card.
const noFormat = _Item('ref.counters.none', ItemKind.tableRow, formats: {});

var _seq = 0;

Attempt att(
  int day,
  Grade grade, {
  ItemDefLike item = particle,
  String probe = 'p1',
  // A template this build writes: an unknown one changes nothing (D3, plan 2026-11-30).
  String template = tWrite,
  bool production = false,
  bool due = true,
  Source source = Source.review,
  int hint = 0,
  bool revealed = false,
  bool spokenClose = false,
  bool lookedAtLesson = false,
  bool englishShown = false,
}) {
  _seq++;
  return Attempt(
    itemId: item.id,
    probeId: probe,
    template: template,
    production: production,
    selfGraded: false,
    atUtc: DateTime.utc(2026, 1, 1, 12).add(Duration(days: day)),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: hint,
    revealed: revealed,
    wasDue: due,
    source: source,
    durationMs: 8000,
    sessionId: 's$_seq',
    spokenClose: spokenClose,
    lookedAtLesson: lookedAtLesson,
    englishShown: englishShown,
  );
}

MasteryState replay(List<Attempt> attempts, [ItemDefLike item = particle]) =>
    masteryFromAttempts(item, attempts);

/// A right answer in [format] on [day].
Attempt right(int day, AttemptFormat format,
        {ItemDefLike item = word, bool due = true}) =>
    att(day, Grade.clear, item: item, template: templateOf[format]!, due: due);

/// The right answers that finish Learning for [item]: each needed credit of each format it
/// has, on days [from], [from]+1 and [from]+2. The item leaves Learning on the last day used.
List<Attempt> learnAll(ItemDefLike item, {int from = 0}) => [
      for (final f in AttemptFormat.values)
        if (item.formats.contains(f))
          for (var k = 0; k < kFormatCreditsNeeded[f]!; k++)
            right(from + k, f, item: item),
    ];

/// The day [learnAll] from [from] ends Learning for [item].
int leftOn(ItemDefLike item, {int from = 0}) =>
    from +
    item.formats
        .map((f) => kFormatCreditsNeeded[f]! - 1)
        .fold(0, (a, b) => a > b ? a : b);

/// Three right due checks on the earliest day of each window after [left].
List<Attempt> threeChecks(int left,
    {ItemDefLike item = word, AttemptFormat format = AttemptFormat.write}) {
  var day = left;
  return [
    for (final w in kCheckWindows) right(day += w.min, format, item: item),
  ];
}

void main() {
  group('grades (D17, D22)', () {
    test('machine-checked: right with no hint is clear', () {
      expect(
          gradeAnswer(outcome: Outcome.right, selfGraded: false), Grade.clear);
    });

    test('machine-checked: any hint below the revealing level is hinted', () {
      expect(
          gradeAnswer(
              outcome: Outcome.right,
              selfGraded: false,
              hintLevel: 1,
              revealingHintLevel: 3),
          Grade.hinted);
      expect(
          gradeAnswer(
              outcome: Outcome.right,
              selfGraded: false,
              hintLevel: 2,
              revealingHintLevel: 3),
          Grade.hinted);
    });

    test('a hint level at or above the revealing one is wrong', () {
      for (final level in [3, 4]) {
        expect(
            gradeAnswer(
                outcome: Outcome.right,
                selfGraded: false,
                hintLevel: level,
                revealingHintLevel: 3),
            Grade.wrong);
        expect(
            gradeAnswer(
                outcome: Outcome.right,
                selfGraded: true,
                hintLevel: level,
                revealingHintLevel: 3),
            Grade.wrong);
      }
      expect(
          gradeAnswer(
              outcome: Outcome.none,
              selfGraded: false,
              hintLevel: 3,
              revealingHintLevel: 3),
          Grade.wrong);
    });

    test('a reveal on a machine-checked probe is wrong, even before trying',
        () {
      expect(
          gradeAnswer(
              outcome: Outcome.right, selfGraded: false, revealed: true),
          Grade.wrong);
      expect(
          gradeAnswer(outcome: Outcome.none, selfGraded: false, revealed: true),
          Grade.wrong);
    });

    test('speech close and a second try are hinted', () {
      expect(
          gradeAnswer(outcome: Outcome.close, selfGraded: false), Grade.hinted);
      expect(
          gradeAnswer(
              outcome: Outcome.right, selfGraded: false, secondTry: true),
          Grade.hinted);
    });

    test('wrong is wrong, nothing heard is unscored, a self override is self',
        () {
      expect(
          gradeAnswer(outcome: Outcome.wrong, selfGraded: false), Grade.wrong);
      expect(gradeAnswer(outcome: Outcome.none, selfGraded: false),
          Grade.unscored);
      expect(
          gradeAnswer(
              outcome: Outcome.none, selfGraded: false, selfOverride: true),
          Grade.self);
    });

    test('a self override never replaces a verified verdict', () {
      expect(
          gradeAnswer(
              outcome: Outcome.wrong, selfGraded: false, selfOverride: true),
          Grade.wrong);
      expect(
          gradeAnswer(
              outcome: Outcome.close, selfGraded: false, selfOverride: true),
          Grade.hinted);
      expect(
          gradeAnswer(
              outcome: Outcome.right, selfGraded: false, selfOverride: true),
          Grade.clear);
    });

    test('an Attempt refuses a clear that carries a hint level (PIN-3)', () {
      expect(() => att(0, Grade.clear, hint: 1), throwsAssertionError);
      expect(att(0, Grade.hinted, hint: 1).grade, Grade.hinted);
      // A spoken close is always hinted (PIN-10).
      expect(
          () => att(0, Grade.clear, spokenClose: true), throwsAssertionError);
      expect(
          () => att(0, Grade.wrong, spokenClose: true), throwsAssertionError);
    });

    test('self-graded: Got it after the reveal is clear, Missed it is wrong',
        () {
      expect(
          gradeAnswer(outcome: Outcome.right, selfGraded: true, revealed: true),
          Grade.clear);
      expect(
          gradeAnswer(outcome: Outcome.wrong, selfGraded: true, revealed: true),
          Grade.wrong);
    });

    test('self-graded: a hint taken before the reveal makes Got it hinted', () {
      expect(
          gradeAnswer(
              outcome: Outcome.right,
              selfGraded: true,
              revealed: true,
              hintLevel: 1,
              revealingHintLevel: 3),
          Grade.hinted);
    });

    test('the FSRS rating of each grade (D12)', () {
      expect(fsrsRatingFor(Grade.clear), kRatingGood);
      expect(fsrsRatingFor(Grade.hinted), kRatingHard);
      expect(fsrsRatingFor(Grade.self), kRatingHard);
      expect(fsrsRatingFor(Grade.wrong), kRatingAgain);
      expect(fsrsRatingFor(Grade.unscored), isNull);
    });

    test('only clear earns mastery credit; hinted never does (PIN-3)', () {
      expect(earnsMasteryCredit(Grade.clear), isTrue);
      for (final g in [Grade.hinted, Grade.self, Grade.wrong, Grade.unscored]) {
        expect(earnsMasteryCredit(g), isFalse, reason: '$g');
      }
    });

    test('earnsMasteryCredit and masteryAfter agree on every grade (PIN-3)',
        () {
      for (final g in Grade.values) {
        final s = replay([att(0, g)]);
        expect(s.ticks(AttemptFormat.write), earnsMasteryCredit(g) ? 1 : 0,
            reason: '$g');
      }
    });
  });

  group('Learning: ticks per format (End state 2)', () {
    test('no attempts is New, with no ticks and no checks', () {
      final s = replay(const [], word);
      expect(s.status, MasteryStatus.neu);
      expect(s.ticksByFormat, isEmpty);
      expect(s.checks, 0);
      expect(s.leftLearningOn, isNull);
    });

    test('the needs: pick 1, hear 3, say 3, write 3', () {
      expect(kFormatCreditsNeeded, {
        AttemptFormat.pick: 1,
        AttemptFormat.hear: 3,
        AttemptFormat.say: 3,
        AttemptFormat.write: 3,
      });
    });

    test('a right answer without help earns one tick in its format', () {
      for (final f in AttemptFormat.values) {
        final s = replay([right(0, f)], word);
        expect(s.status, MasteryStatus.learning, reason: f.name);
        expect(s.ticksByFormat, {f: 1}, reason: f.name);
      }
    });

    test('a format earns at most one tick a local day', () {
      final s = replay([
        right(0, AttemptFormat.write),
        right(0, AttemptFormat.write),
        att(0, Grade.clear, item: word, template: 'typed'),
        right(0, AttemptFormat.say),
      ], word);
      expect(s.ticksByFormat, {AttemptFormat.write: 1, AttemptFormat.say: 1},
          reason: 'one per format per day, and each format on its own');
      final next = replay([
        right(0, AttemptFormat.write),
        right(1, AttemptFormat.write),
      ], word);
      expect(next.ticks(AttemptFormat.write), 2,
          reason: 'a new day ticks again');
    });

    test('the last needed tick moves the item to Waiting on that day', () {
      final all = learnAll(word);
      // Every tick but the last write.
      final short =
          all.where((a) => !(a.localDay == 2 && a.template == tWrite));
      final before = replay(short.toList(), word);
      expect(before.status, MasteryStatus.learning);
      expect(before.ticksByFormat, {
        AttemptFormat.pick: 1,
        AttemptFormat.hear: 3,
        AttemptFormat.say: 3,
        AttemptFormat.write: 2,
      });
      final after = replay([...short, right(5, AttemptFormat.write)], word);
      expect(after.status, MasteryStatus.waiting);
      expect(after.leftLearningOn, 5);
      expect(after.checkFrom, 5);
      expect(after.checks, 0);
      expect(replay(all, word).leftLearningOn, leftOn(word));
    });

    test('Learning takes at least 3 days: 3 writes on one day are one tick',
        () {
      final s = replay([
        for (var i = 0; i < 9; i++)
          right(0, AttemptFormat.write, item: particle)
      ]);
      expect(s.status, MasteryStatus.learning);
      expect(s.ticks(AttemptFormat.write), 1);
    });

    test('only the formats the item has: a write-only item needs 3 writes', () {
      final s = replay([
        right(0, AttemptFormat.write, item: particle),
        right(1, AttemptFormat.write, item: particle),
        right(1, AttemptFormat.pick, item: particle),
      ]);
      expect(s.status, MasteryStatus.learning,
          reason: 'a pick it has no card for never stands in for a write');
      expect(replay([...learnAll(particle)]).status, MasteryStatus.waiting);
      expect(replay(learnAll(particle)).leftLearningOn, 2);
    });

    test('a pick-only item leaves Learning after one right pick', () {
      final s =
          replay([right(4, AttemptFormat.pick, item: pickOnly)], pickOnly);
      expect(s.status, MasteryStatus.waiting);
      expect(s.leftLearningOn, 4);
    });

    test('an item with no format never leaves Learning', () {
      final s = replay([
        for (var d = 0; d < 5; d++)
          for (final f in AttemptFormat.values) right(d, f, item: noFormat)
      ], noFormat);
      expect(s.status, MasteryStatus.learning);
    });

    test('a miss in Learning keeps the ticks: the item stays in review', () {
      final s = replay([
        right(0, AttemptFormat.write, item: particle),
        right(1, AttemptFormat.write, item: particle),
        att(2, Grade.wrong),
        right(3, AttemptFormat.write, item: particle),
      ]);
      expect(s.status, MasteryStatus.waiting);
      expect(s.leftLearningOn, 3);
    });

    test('help earns nothing and is never a miss', () {
      final helped = [
        att(1, Grade.hinted, hint: 1),
        att(1, Grade.clear, lookedAtLesson: true),
        att(1, Grade.wrong, revealed: true),
        att(1, Grade.wrong, lookedAtLesson: true),
        att(1, Grade.clear, item: word, template: tPick, englishShown: true),
      ];
      for (final a in helped) {
        final item = a.itemId == word.id ? word : particle;
        final s = replay([a], item);
        expect(s.ticksByFormat, isEmpty, reason: '$a');
      }
      // "Show English" is free in write and say.
      final english = replay([
        att(1, Grade.clear, item: word, template: tWrite, englishShown: true),
        att(1, Grade.clear, item: word, template: tSay, englishShown: true),
      ], word);
      expect(english.ticksByFormat,
          {AttemptFormat.say: 1, AttemptFormat.write: 1});
    });

    test('hinted, self, a spoken close, unscored and Say-it earn nothing', () {
      final s = replay([
        att(0, Grade.hinted, hint: 1),
        att(0, Grade.self),
        att(1, Grade.hinted, template: tSay, spokenClose: true),
        att(1, Grade.unscored),
        att(2, Grade.clear, source: Source.sayIt),
        att(2, Grade.clear, template: kSayItTemplate),
      ]);
      expect(s.ticksByFormat, isEmpty);
    });

    test('a first scored answer moves New to Learning; unscored does not', () {
      expect(replay([att(0, Grade.unscored)]).status, MasteryStatus.neu);
      expect(replay([att(0, Grade.wrong)]).status, MasteryStatus.learning);
      expect(replay([att(0, Grade.hinted, hint: 1)]).status,
          MasteryStatus.learning);
    });

    test('an old keep-sharp source folds as ordinary credit (D18)', () {
      final s = replay([
        att(0, Grade.clear, source: Source.keepSharp),
        att(1, Grade.clear),
        att(2, Grade.clear),
      ]);
      expect(s.status, MasteryStatus.waiting);
    });

    test(
        'early practice earns no tick; its wrong moves New to Learning (PIN-14)',
        () {
      for (final g in [Grade.clear, Grade.hinted, Grade.self]) {
        final s = replay([
          att(1, g,
              source: Source.early,
              due: false,
              hint: g == Grade.hinted ? 1 : 0),
        ]);
        expect(s, MasteryState.initial(particle.id), reason: g.name);
      }
      final wrong =
          replay([att(1, Grade.wrong, source: Source.early, due: false)]);
      expect(wrong.status, MasteryStatus.learning);
      expect(wrong.ticksByFormat, isEmpty);
      final ticked = replay([
        att(0, Grade.clear),
        att(1, Grade.clear, source: Source.early, due: false),
        att(2, Grade.wrong, source: Source.early, due: false),
      ]);
      expect(ticked.ticks(AttemptFormat.write), 1,
          reason: 'an early wrong is a miss, and a miss keeps the ticks');
    });

    test('the old rule\'s Mastered history is not Mastered (A1)', () {
      // Four due clears, the last 21 days after the one before: Mastered under the old rule.
      final s = replay([
        for (final d in [0, 2, 8, 29]) att(d, Grade.clear)
      ]);
      expect(s.status, MasteryStatus.waiting,
          reason: 'it left Learning on day 8 and day 29 is its first check');
      expect(s.leftLearningOn, 8);
      expect(s.checks, 1);
      expect(s.masteredOn, isNull);
    });
  });

  group('Mastery: 3 surprise checks (End state 3)', () {
    final left = leftOn(word);
    final learned = learnAll(word);

    test('the windows: 2 to 5, 5 to 12 and 12 to 21 days', () {
      expect(kChecksToMaster, 3);
      expect(kCheckWindows, [
        (min: 2, max: 5),
        (min: 5, max: 12),
        (min: 12, max: 21),
      ]);
      expect(kCheckWindows.fold(0, (n, w) => n + w.min), 19);
      expect(kCheckWindows.fold(0, (n, w) => n + w.max), 38);
    });

    test('3 right checks in the 3 windows make the item Mastered', () {
      final checks = threeChecks(left);
      var s = replay(learned, word);
      final seen = <int>[];
      for (final c in checks) {
        s = masteryAfter(s, c, word);
        seen.add(s.checks);
      }
      expect(seen, [1, 2, 3]);
      expect(s.status, MasteryStatus.mastered);
      expect(s.masteredOn, left + 19);
      expect(checks.map((c) => c.localDay - left), [2, 7, 19]);
    });

    test('each window counts from the step before it', () {
      final s = replay([
        ...learned,
        right(left + 4, AttemptFormat.say),
        right(left + 4 + 6, AttemptFormat.write),
        right(left + 4 + 6 + 15, AttemptFormat.hear),
      ], word);
      expect(s.status, MasteryStatus.mastered);
      expect(s.masteredOn, left + 25);
    });

    test('a due answer before its window opens is no check, right or wrong',
        () {
      final early = [
        right(left + 1, AttemptFormat.write),
        att(left + 1, Grade.wrong, item: word, template: tSay),
      ];
      final s = replay([...learned, ...early], word);
      expect(s.status, MasteryStatus.waiting);
      expect(s.checks, 0);
      // Check 2 before its window: 4 days after check 1.
      final t = replay([
        ...learned,
        right(left + 2, AttemptFormat.write),
        att(left + 6, Grade.wrong, item: word),
      ], word);
      expect([t.status, t.checks], [MasteryStatus.waiting, 1]);
    });

    test('a late check still counts: a break moves no state', () {
      final s = replay([
        ...learned,
        right(left + 40, AttemptFormat.write),
        right(left + 90, AttemptFormat.say),
        right(left + 200, AttemptFormat.write),
      ], word);
      expect(s.status, MasteryStatus.mastered);
    });

    test('an answer not due, or early practice, is never a check', () {
      final s = replay([
        ...learned,
        right(left + 3, AttemptFormat.write, due: false),
        att(left + 3, Grade.clear,
            item: word, source: Source.early, due: false),
        att(left + 4, Grade.wrong, item: word, due: false),
        att(left + 4, Grade.wrong, item: word, source: Source.early),
      ], word);
      expect(s.status, MasteryStatus.waiting);
      expect(s.checks, 0);
      expect(s.ticks(AttemptFormat.write), 3, reason: 'no miss counted');
    });

    test('a miss before Mastered returns the item to Learning from zero', () {
      final miss = att(left + 2 + 5, Grade.wrong, item: word);
      final s = replay(
          [...learned, right(left + 2, AttemptFormat.write), miss], word);
      expect(s.status, MasteryStatus.learning);
      expect(s.ticksByFormat, isEmpty);
      expect(s.checks, 0);
      expect(s.leftLearningOn, isNull);
      expect(s.checkFrom, isNull);
      // It learns again from zero, and its checks count from the new day.
      final again = replay([
        ...learned,
        right(left + 2, AttemptFormat.write),
        miss,
        ...learnAll(word, from: 30),
      ], word);
      expect(again.status, MasteryStatus.waiting);
      expect(again.leftLearningOn, 32);
    });

    test('a help or an unscored answer on a check is never a miss', () {
      final s = replay([
        ...learned,
        att(left + 3, Grade.hinted, item: word, hint: 1),
        att(left + 3, Grade.wrong, item: word, revealed: true),
        att(left + 3, Grade.wrong, item: word, lookedAtLesson: true),
        att(left + 3, Grade.unscored, item: word, template: tSay),
        att(left + 3, Grade.self, item: word),
      ], word);
      expect(s.status, MasteryStatus.waiting);
      expect(s.checks, 0);
      expect(s.ticks(AttemptFormat.write), 3);
    });

    test('one check a day: the window moves to the check\'s day', () {
      final s = replay([
        ...learned,
        right(left + 2, AttemptFormat.write),
        right(left + 2, AttemptFormat.say),
      ], word);
      expect(s.checks, 1);
      expect(s.checkFrom, left + 2);
    });

    test('a miss after Mastered keeps the label and resets the checks to 0',
        () {
      final mastered = [...learned, ...threeChecks(left)];
      final at = left + 30;
      final s = replay([...mastered, att(at, Grade.wrong, item: word)], word);
      expect(s.status, MasteryStatus.mastered);
      expect(s.checks, 0);
      expect(s.masteredOn, left + 19, reason: 'points never go down');
      expect(s.checkFrom, at);
      // 3 new right checks fill them again; the Mastered day stays the first.
      final again = replay(
          [...mastered, att(at, Grade.wrong, item: word), ...threeChecks(at)],
          word);
      expect(again.checks, 3);
      expect(again.masteredOn, left + 19);
    });

    test(
        'a Mastered item with its 3 checks: a right due review changes no check',
        () {
      final mastered = replay([...learned, ...threeChecks(left)], word);
      final s =
          masteryAfter(mastered, right(left + 60, AttemptFormat.write), word);
      expect(s.checks, 3);
      expect(s.status, MasteryStatus.mastered);
    });

    test('no item reaches Mastered sooner than 19 days after it left Learning',
        () {
      // A right due answer every day, in every format, from the first day.
      var s = MasteryState.initial(word.id);
      int? masteredOn, leftLearning;
      for (var d = 0; d < 60 && masteredOn == null; d++) {
        for (final f in AttemptFormat.values) {
          s = masteryAfter(s, right(d, f), word);
        }
        leftLearning ??= s.leftLearningOn;
        if (s.status == MasteryStatus.mastered) masteredOn = d;
      }
      expect(leftLearning, 2);
      expect(masteredOn, leftLearning! + 19);
    });

    test('kept reviews count the due answers on a Mastered item', () {
      final s = replay([
        ...learned,
        ...threeChecks(left),
        right(left + 40, AttemptFormat.write),
        att(left + 50, Grade.hinted, item: word, hint: 1),
        att(left + 55, Grade.clear, item: word, due: false),
        right(left + 60, AttemptFormat.say),
      ], word);
      expect(s.keptReviews, 3);
      expect(s.keptClear, 2);
    });

    test('a cached old-rule Shaky state folds as Mastered', () {
      const shaky = MasteryState(
          itemId: 'L30_02', status: MasteryStatus.shaky, masteredOn: 3);
      var s = masteryAfter(shaky, right(50, AttemptFormat.write), word);
      expect(s.status, MasteryStatus.mastered);
      expect(s.checks, 0, reason: 'the first answer starts the first window');
      for (final c in threeChecks(50)) {
        s = masteryAfter(s, c, word);
      }
      expect(s.checks, 3);
      expect(s.masteredOn, 3);
    });
  });

  group('the cached state', () {
    test('an old-rule cache reads without a throw', () {
      final s = MasteryState.fromJson({
        'itemId': 'g1',
        'status': 'shaky',
        'clears': [
          {'day': 1, 'template': 'cloze', 'production': true, 'probeId': 'p'}
        ],
        'hintStreak': 1,
        'lastScoredDay': 9,
        'masteredOn': 4,
        'shakyOn': 9,
      });
      expect(s.status, MasteryStatus.shaky);
      expect(s.credits, isEmpty, reason: 'old clears are not credits');
      expect(s.checks, 0);
      expect(MasteryState.fromJson({'itemId': 'g1', 'status': 'later'}).status,
          MasteryStatus.learning,
          reason: 'an unknown status never throws');
    });

    test(
        'waitsForCheck: Waiting, or Mastered after a miss reset its checks '
        '(plan 2026-11-30, Task 10)', () {
      const s = MasteryState.initial('w');
      expect(s.waitsForCheck, isFalse, reason: 'New');
      expect(s.copyWith(status: MasteryStatus.learning).waitsForCheck, isFalse);
      for (final checks in [0, 1, 2]) {
        expect(
            s
                .copyWith(status: MasteryStatus.waiting, checks: checks)
                .waitsForCheck,
            isTrue);
        expect(
            s
                .copyWith(status: MasteryStatus.mastered, checks: checks)
                .waitsForCheck,
            isTrue,
            reason: 'a miss after Mastered resets the checks');
        expect(
            s
                .copyWith(status: MasteryStatus.shaky, checks: checks)
                .waitsForCheck,
            isTrue,
            reason: 'an old-rule Shaky item folds as Mastered');
      }
      expect(
          s
              .copyWith(status: MasteryStatus.mastered, checks: kChecksToMaster)
              .waitsForCheck,
          isFalse,
          reason: 'all its checks: FSRS spaces it');
      final waiting = replay(learnAll(word), word);
      expect(waiting.status, MasteryStatus.waiting);
      expect(waiting.waitsForCheck, isTrue);
    });
  });

  group('purity (PIN-1)', () {
    test('the state is the fold of the item\'s own attempts', () {
      final left = leftOn(word);
      final history = [
        ...learnAll(word),
        ...threeChecks(left),
        att(left + 30, Grade.wrong, item: word),
        right(left + 33, AttemptFormat.say),
        att(left + 33, Grade.hinted, item: word, hint: 1),
      ];
      // The stored state is enough to continue the fold (D14): replay a prefix,
      // round-trip it through JSON, then fold the rest onto it.
      final whole = replay(history, word);
      for (var k = 0; k <= history.length; k++) {
        final prefix = replay(history.sublist(0, k), word);
        var s = MasteryState.fromJson(
            jsonDecode(jsonEncode(prefix.toJson())) as Map<String, dynamic>);
        for (final a in history.sublist(k)) {
          s = masteryAfter(s, a, word);
        }
        expect(s, whole, reason: 'split at $k');
      }
    });

    // masteryAfter refuses a mismatch on either side: the attempt's item or the def's item.
    // Each arm has its own case so deleting one arm turns one case red.
    final refused = throwsA(isA<ArgumentError>()
        .having((e) => e.message, 'message', contains('applied to')));

    test('an attempt for another item is refused', () {
      expect(
          () => masteryAfter(MasteryState.initial(particle.id),
              att(0, Grade.clear, item: word), particle),
          refused);
    });

    test('a def for another item is refused', () {
      expect(
          () => masteryAfter(
              MasteryState.initial(particle.id), att(0, Grade.clear), word),
          refused);
    });

    test('a replay refuses an attempt for another item', () {
      expect(() => replay([att(0, Grade.clear, item: word)]), refused);
    });

    test('Attempt and MasteryState survive a JSON round trip', () {
      // production true with selfGraded false (the helper's fixed value), so a swap of those
      // two keys reads differently here even where `mirror` has both true.
      final a = att(3, Grade.hinted, hint: 2, revealed: true, production: true);
      expect(Attempt.fromJson(a.toJson()), a);
      final full = Attempt(
        id: 7,
        itemId: particle.id,
        probeId: 'p1',
        template: 'cloze',
        production: false,
        selfGraded: false,
        atUtc: DateTime.utc(2026, 1, 4, 12),
        localDay: 3,
        grade: Grade.clear,
        rating: kRatingGood,
        wasDue: true,
        source: Source.review,
        elapsedDays: 2.5,
        rBefore: 0.9,
        rAfter: 0.95,
        sBefore: 10.0,
        sAfter: 12.5,
        durationMs: 8000,
        sessionId: 's-full',
      );
      final decoded = Attempt.fromJson(full.toJson());
      expect(decoded, full);
      expect(decoded.id, 7);
      expect(decoded.elapsedDays, 2.5);
      expect(decoded.rBefore, 0.9);
      expect(decoded.rAfter, 0.95);
      expect(decoded.sBefore, 10.0);
      expect(decoded.sAfter, 12.5);
      expect(decoded.sBefore, isNot(decoded.sAfter));
      expect(decoded.rBefore, isNot(decoded.rAfter));
      // The mirror of `full`: every enum, nullable and small int takes its other value, and
      // across `a`, `full` and `mirror` every pair of bool fields differs on at least one, so
      // a swapped or hard-coded key reads differently somewhere. Encoded to text and back, so
      // the map is JSON-encodable as well (D14).
      final mirror = Attempt(
        id: null,
        itemId: word.id,
        probeId: 'p2',
        template: 'choose',
        production: true,
        selfGraded: true,
        atUtc: DateTime.utc(2026, 2, 5, 6),
        localDay: 35,
        grade: Grade.self,
        rating: kRatingHard,
        hintLevel: 1,
        revealed: false,
        wasDue: false,
        source: Source.keepSharp,
        elapsedDays: null,
        rBefore: null,
        rAfter: null,
        sBefore: null,
        sAfter: null,
        durationMs: 0,
        sessionId: 's-mirror',
      );
      final mirrorDecoded = Attempt.fromJson(
          jsonDecode(jsonEncode(mirror.toJson())) as Map<String, dynamic>);
      expect(mirrorDecoded, mirror);
      expect(mirrorDecoded.id, isNull);
      expect(mirrorDecoded.production, isTrue);
      expect(mirrorDecoded.selfGraded, isTrue);
      expect(mirrorDecoded.grade, Grade.self);
      expect(mirrorDecoded.rating, kRatingHard);
      expect(mirrorDecoded.wasDue, isFalse);
      expect(mirrorDecoded.source, Source.keepSharp);
      expect(mirrorDecoded.elapsedDays, isNull);
      // An unscored row logs no FSRS rating (fsrsRatingFor returns null), and Task 8 replays
      // such rows from the log (D14). `a`, `full` and `mirror` all carry a rating, so a
      // defaulted or non-nullable rating reads differently here and nowhere else.
      final u = att(4, Grade.unscored);
      final uDecoded = Attempt.fromJson(
          jsonDecode(jsonEncode(u.toJson())) as Map<String, dynamic>);
      expect(uDecoded, u);
      expect(uDecoded.rating, isNull);
      expect(uDecoded.grade, Grade.unscored);
      // The spoken close mark (PIN-10) round-trips, and an attempt without it writes no key,
      // so a record from before the mark exports byte for byte as it was (End state 8).
      final c = att(5, Grade.hinted, spokenClose: true);
      final cDecoded = Attempt.fromJson(
          jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
      expect(cDecoded, c);
      expect(cDecoded.spokenClose, isTrue);
      expect(c.toJson()['spokenClose'], isTrue);
      expect(a.toJson().containsKey('spokenClose'), isFalse);
      expect(Attempt.fromJson(a.toJson()).spokenClose, isFalse,
          reason: 'an old row reads as no close');
      expect(Attempt.fromJson({...u.toJson(), 'spokenClose': true}).spokenClose,
          isFalse,
          reason: 'only a hinted row can carry the mark');

      // Every MasteryState field takes a distinct value somewhere below, so a dropped or
      // swapped key reads differently.
      MasteryState roundTrip(MasteryState s) => MasteryState.fromJson(
          jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      final learning = MasteryState(
        itemId: word.id,
        status: MasteryStatus.learning,
        credits: const [
          ClearRef(day: 5, template: 't2', production: true, probeId: 'p2'),
          ClearRef(day: 9, template: 't1', production: false, probeId: 'p1'),
        ],
        lastScoredDay: 9,
      );
      final learningDecoded = roundTrip(learning);
      expect(learningDecoded, learning);
      expect(learningDecoded.credits.first.production, isTrue);
      expect(learningDecoded.credits.last.production, isFalse);
      expect(learningDecoded.masteredOn, isNull);
      expect(learningDecoded.leftLearningOn, isNull);
      final left = leftOn(word);
      final waiting = replay(
          [...learnAll(word), right(left + 3, AttemptFormat.write)], word);
      expect(roundTrip(waiting), waiting);
      expect([waiting.leftLearningOn, waiting.checks, waiting.checkFrom],
          [left, 1, left + 3]);
      final kept = replay([
        ...learnAll(word),
        ...threeChecks(left),
        right(left + 40, AttemptFormat.write),
        att(left + 50, Grade.wrong, item: word),
        right(left + 60, AttemptFormat.say),
      ], word);
      final keptDecoded = roundTrip(kept);
      expect(keptDecoded, kept);
      expect(keptDecoded.status, MasteryStatus.mastered);
      expect(keptDecoded.keptReviews, 3);
      expect(keptDecoded.keptClear, 2);
      expect(keptDecoded.masteredOn, left + 19);
      expect(keptDecoded.checks, 1);
      expect(keptDecoded.checkFrom, left + 60);
      const shaky = MasteryState(
          itemId: 'g', status: MasteryStatus.shaky, shakyOn: 7, masteredOn: 2);
      expect(roundTrip(shaky), shaky);
      expect(roundTrip(shaky).shakyOn, 7);
    });
  });

  group('unknown values (plan 2026-11-30, Task 1, D3)', () {
    // A grade, source or template a later build writes. Each reads as an `unknown` member,
    // keeps its raw string for write-back, and changes no mastery state.
    Map<String, dynamic> wireOf(Attempt a) =>
        jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>;

    test('an unknown grade reads as Grade.unknown and writes back its raw name',
        () {
      final raw = {...wireOf(att(3, Grade.clear)), 'grade': 'futureGrade'};
      final a = Attempt.fromJson(raw);
      expect(a.grade, Grade.unknown);
      expect(a.rawGrade, 'futureGrade');
      expect(a.toJson()['grade'], 'futureGrade');
      expect(wireOf(a), raw, reason: 'written back unchanged');
      expect(Attempt.fromJson(wireOf(a)), a);
      expect(fsrsRatingFor(Grade.unknown), isNull);
      expect(earnsMasteryCredit(Grade.unknown), isFalse);
      expect(a.hasUnknownValue, isTrue);
    });

    test(
        'an unknown source reads as Source.unknown and writes back its raw name',
        () {
      final raw = {...wireOf(att(3, Grade.clear)), 'source': 'futureSource'};
      final a = Attempt.fromJson(raw);
      expect(a.source, Source.unknown);
      expect(a.rawSource, 'futureSource');
      expect(wireOf(a), raw, reason: 'written back unchanged');
      expect(a.hasUnknownValue, isTrue);
    });

    test('an unknown template keeps its raw string and reads as unknown', () {
      final raw = {
        ...wireOf(att(3, Grade.clear)),
        'template': 'futureTemplate'
      };
      final a = Attempt.fromJson(raw);
      expect(a.template, 'futureTemplate');
      expect(a.templateKind, AttemptTemplate.unknown);
      expect(isKnownTemplate('futureTemplate'), isFalse);
      expect(wireOf(a), raw, reason: 'written back unchanged');
      expect(a.hasUnknownValue, isTrue);
      expect(att(3, Grade.clear).hasUnknownValue, isFalse);
    });

    test('an unknown body field on a known attempt is kept and written back',
        () {
      // A later build adds fields to a known-kind attempt (#261). This build keeps them.
      final raw = {
        ...wireOf(att(3, Grade.clear)),
        'futureField': 'kept',
        'futureNested': {
          'a': [1, 2]
        },
      };
      final a = Attempt.fromJson(raw);
      expect(a.hasUnknownValue, isFalse);
      expect(a.extra, {
        'futureField': 'kept',
        'futureNested': {
          'a': [1, 2]
        },
      });
      expect(wireOf(a), raw, reason: 'written back unchanged');
      expect(Attempt.fromJson(wireOf(a)), a);
      // Built from the same wire, so only the extra fields differ. Both orders, no throw.
      final bare = Attempt.fromJson(Map.of(raw)
        ..remove('futureField')
        ..remove('futureNested'));
      expect(bare.extra, isEmpty);
      expect(a == bare, isFalse,
          reason: 'the extra fields are part of the answer');
      expect(bare == a, isFalse, reason: 'equality is symmetric');
      final other = Attempt.fromJson({...raw, 'futureField': 'changed'});
      expect(a == other, isFalse, reason: 'extra compares by content');
      expect(other == a, isFalse);
      final same = Attempt.fromJson(Map.of(raw));
      expect([a == same, same == a, a.hashCode == same.hashCode],
          [true, true, true]);
      final stamped = a.withEvent(eventId: 'e1', deviceId: 'd1');
      expect(stamped.toJson()['futureField'], 'kept');
      expect(
          stamped.toJson().keys.toList().sublist(stamped.toJson().length - 2),
          ['eventId', 'deviceId'],
          reason: 'the event fields stay last');
      // A field a later build adds gives the attempt no credit and takes none away.
      final plain = replay([att(0, Grade.clear), att(2, Grade.clear)]);
      expect(masteryAfter(plain, a, particle),
          masteryAfter(plain, att(3, Grade.clear), particle));
    });

    test('a known grade, source or template writes no raw value', () {
      final a = Attempt.fromJson(wireOf(att(3, Grade.clear)));
      expect([a.rawGrade, a.rawSource], [null, null]);
      expect(a.templateKind, isNot(AttemptTemplate.unknown));
    });

    test('every template the catalog and the drills write is known', () {
      for (final t in [
        ...kTemplateModes.keys,
        kSayItTemplate,
        kSayCardTemplate,
        kConjugateTemplate,
        kCellTemplate,
        kPairToTransitive,
        kPairToIntransitive,
        'fill',
        'choose',
        'cloze',
        'card',
        'spoken',
        'typed',
      ]) {
        expect(isKnownTemplate(t), isTrue, reason: t);
      }
    });

    test(
        'masteryAfter treats an unknown grade, source or template as no change',
        () {
      Attempt unknownBy(String key, String value, int day, Grade grade) =>
          Attempt.fromJson({...wireOf(att(day, grade)), key: value});
      // A Learning state with two ticks, a Waiting one and a Mastered one.
      final learning = replay([att(0, Grade.clear), att(2, Grade.clear)]);
      final waiting = replay(learnAll(particle));
      final mastered =
          replay([...learnAll(particle), ...threeChecks(2, item: particle)]);
      expect(learning.status, MasteryStatus.learning);
      expect(waiting.status, MasteryStatus.waiting);
      expect(mastered.status, MasteryStatus.mastered);
      for (final state in [learning, waiting, mastered]) {
        for (final grade in [Grade.clear, Grade.wrong, Grade.hinted]) {
          for (final (key, value) in [
            ('grade', 'futureGrade'),
            ('source', 'futureSource'),
            ('template', 'futureTemplate'),
          ]) {
            final a = unknownBy(key, value, 40, grade);
            expect(masteryAfter(state, a, particle), same(state),
                reason: '$key $value on ${state.status} (${grade.name})');
          }
        }
      }
      // A replay with unknown rows lands where it would without them.
      final plain = [att(0, Grade.clear), att(2, Grade.clear)];
      final mixed = [
        plain[0],
        unknownBy('grade', 'futureGrade', 1, Grade.wrong),
        unknownBy('template', 'futureTemplate', 1, Grade.wrong),
        unknownBy('source', 'futureSource', 1, Grade.wrong),
        plain[1],
      ];
      expect(replay(mixed), replay(plain));
    });
  });

  group(
      'the old rule is gone from the code and the docs (plan 2026-11-30, Task 22)',
      () {
    // The same scan as the task's acceptance check: no label or constant of the clears rule or
    // the old plan sections in lib or the two docs. attempt.dart keeps the legacy wire value
    // `Source.keepSharp` (D18), and so does any line naming it or its wire string.
    final retired = RegExp(
        r'(4|four)\s+clears|kClearsToMaster|kFinalGapDays|kRegainClears|keep[-_ ]?sharp|'
        r'warm[-_ ]?up',
        caseSensitive: false);
    final legacyWire = RegExp(r"Source\.keepSharp|'keepSharp'|keepSharpRan");

    List<String> hitsIn(File file) {
      final hits = <String>[];
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (retired.hasMatch(lines[i]) && !legacyWire.hasMatch(lines[i])) {
          hits.add('${file.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
      return hits;
    }

    test('no file under lib names an old-rule label or constant', () {
      final hits = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File) continue;
        if (entity.uri.pathSegments.last == 'attempt.dart') continue;
        hits.addAll(hitsIn(entity));
      }
      expect(hits, isEmpty);
    });

    test(
        'the lesson doc and the journeys doc name no old-rule label or constant',
        () {
      final hits = [
        ...hitsIn(File('docs/japanese-lessons.md')),
        ...hitsIn(File('docs/testing/journeys.md')),
      ];
      expect(hits, isEmpty);
    });

    test('the scan catches an old-rule line and passes a legacy wire value',
        () {
      // The scan must be able to fail, and must not flag the wire values D18 keeps.
      for (final line in [
        'Learning with its count, n of `kClearsToMaster`',
        'four  clears on four days',
        '- **Warm-up**, after a break only',
        'the Keep-sharp section',
        'kRegainClears clears win it back',
      ]) {
        expect(retired.hasMatch(line) && !legacyWire.hasMatch(line), isTrue,
            reason: line);
      }
      for (final line in [
        "'keep' || 'keepSharp' => keep,",
        'source: Source.keepSharp,',
      ]) {
        expect(retired.hasMatch(line) && !legacyWire.hasMatch(line), isFalse,
            reason: line);
      }
    });
  });

  group('answerProgressOf: what one answer moved (#319)', () {
    AnswerProgress? moved(MasteryState before, Attempt a,
            [ItemDefLike item = word]) =>
        answerProgressOf(before, masteryAfter(before, a, item));

    test(
        'a right answer in Learning is a tick in its format, with the count after',
        () {
      final s0 = MasteryState.initial(word.id);
      expect(moved(s0, right(0, AttemptFormat.say)),
          const AnswerProgress.tick(AttemptFormat.say, 1));
      final s1 = replay([right(0, AttemptFormat.say)], word);
      expect(moved(s1, right(1, AttemptFormat.say)),
          const AnswerProgress.tick(AttemptFormat.say, 2));
    });

    test('a second right answer in one format on one day moves nothing', () {
      final s1 = replay([right(0, AttemptFormat.say)], word);
      expect(moved(s1, right(0, AttemptFormat.say)), isNull);
    });

    test('the last tick of Learning is still a tick', () {
      final learned = learnAll(word);
      final before = replay(learned.sublist(0, learned.length - 1), word);
      final after = masteryAfter(before, learned.last, word);
      expect(after.status, MasteryStatus.waiting);
      expect(answerProgressOf(before, after)!.isTick, isTrue);
    });

    test('a hint, early practice and a miss move nothing', () {
      final s0 = MasteryState.initial(word.id);
      expect(
          moved(s0, att(0, Grade.hinted, item: word, template: tSay, hint: 1)),
          isNull);
      expect(
          moved(
              s0,
              att(0, Grade.clear,
                  item: word,
                  template: tSay,
                  source: Source.early,
                  due: false)),
          isNull);
      final s1 = replay([right(0, AttemptFormat.say)], word);
      expect(
          moved(s1, att(1, Grade.wrong, item: word, template: tSay)), isNull);
    });

    test(
        'a right surprise check is a check, with the count after; the third too',
        () {
      final left = leftOn(word);
      final checks = threeChecks(left);
      var s = replay(learnAll(word), word);
      final seen = <AnswerProgress?>[];
      for (final c in checks) {
        seen.add(moved(s, c));
        s = masteryAfter(s, c, word);
      }
      expect(seen, const [
        AnswerProgress.check(1),
        AnswerProgress.check(2),
        AnswerProgress.check(3),
      ]);
      expect(s.status, MasteryStatus.mastered);
    });

    test('a due answer before its check window opens moves nothing', () {
      final left = leftOn(word);
      final waiting = replay(learnAll(word), word);
      expect(moved(waiting, right(left + 1, AttemptFormat.write)), isNull);
    });
  });
}
