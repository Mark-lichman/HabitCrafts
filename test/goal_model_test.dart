// Tests for the pure goal model (plan 2026-11-30, Task 23): big goals, small goals, the
// self-assessment, skill status and gates, the goal source daily practice reads (D14), and
// the points rules.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

BigGoal _big({
  String id = 'coffee',
  GoalStatus status = GoalStatus.active,
  int startDay = 300,
}) =>
    BigGoal(
      id: id,
      why: 'I want to talk with Takako-san in her language.',
      endState: 'A 30-minute coffee with no English, or a little.',
      startDay: startDay,
      dueDay: 450,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(
          cue: 'I feel too tired to study',
          action: 'do the daily practice before dinner'),
      status: status,
    );

SmallGoal _small({
  String id = 'food',
  String bigGoalId = 'coffee',
  List<String> itemIds = const ['w:sushi', 'w:ramen', 'g:ga-suki'],
  List<String> gate = const [],
  int startDay = 300,
  int endDay = 340,
  GoalStatus status = GoalStatus.active,
  int? doneDay,
}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigGoalId,
      canDo:
          'I can tell Takako-san what I like to eat, in short Japanese sentences.',
      itemIds: itemIds,
      gate: gate,
      roots: const {CoreSkill.words, CoreSkill.grammar, CoreSkill.conversation},
      startDay: startDay,
      endDay: endDay,
      milestoneDay: endDay - 2,
      keyPhrase: 'お寿司が好きです。たかこさんは？',
      successQuestions: const [
        'Did I say what I like to eat in Japanese, outside the app?',
        'Did I ask Takako-san what she likes and understand her answer?',
        'Did I get through the food chat with at most a couple of English words?',
      ],
      status: status,
      doneDay: doneDay,
    );

void main() {
  group('BigGoal', () {
    test('holds why, end state, due date, check-in day, if-then and status',
        () {
      final g = _big();
      expect(g.why, contains('Takako-san'));
      expect(g.endState, contains('30-minute coffee'));
      expect(g.dueDay, 450);
      expect(g.checkInWeekday, DateTime.sunday);
      expect(g.ifThen.sentence,
          'If I feel too tired to study, then I will do the daily practice before dinner.');
      expect(g.status, GoalStatus.active);
    });

    test('can be paused or dropped as a normal choice', () {
      final g = _big();
      expect(g.copyWith(status: GoalStatus.paused).status, GoalStatus.paused);
      expect(g.copyWith(status: GoalStatus.dropped).status, GoalStatus.dropped);
      expect(
          g.copyWith(status: GoalStatus.complete).status, GoalStatus.complete);
    });

    test('round-trips through its wire map', () {
      final g = _big(status: GoalStatus.paused);
      expect(BigGoal.fromMap(g.toMap()).toMap(), g.toMap());
    });

    test(
        'an unknown status reads as unknown, keeps its raw name and never throws',
        () {
      final wire = _big().toMap()..['status'] = 'archived';
      final g = BigGoal.fromMap(wire);
      expect(g.status, GoalStatus.unknown);
      expect(g.toMap()['status'], 'archived');
    });

    test('keeps an if-then read as a map not typed Map<String, dynamic>', () {
      final wire = _big().toMap()
        ..['ifThen'] = <Object?, Object?>{
          'cue': 'I feel too tired to study',
          'action': 'do the daily practice before dinner',
        };
      final g = BigGoal.fromMap(wire);
      expect(g.ifThen.cue, 'I feel too tired to study');
      expect(g.ifThen.action, 'do the daily practice before dinner');
      expect(g.toMap(), _big().toMap());
    });
  });

  // The pace saved on the big goal (plan 2026-12-09 starter tree, Task 6, O1, End state 4).
  group('BigGoal pace', () {
    BigGoal paced() => BigGoal.fromMap({
          ..._big().toMap(),
          'practiceDaysPerWeek': 4,
          'sizeEstimate': 300,
        });

    test('an older goal with neither field reads both as null', () {
      final g = BigGoal.fromMap(_big().toMap());
      expect(g.practiceDaysPerWeek, isNull);
      expect(g.sizeEstimate, isNull);
    });

    test('a goal with no pace writes the old key set, and no pace keys', () {
      // A literal set, not one built from BigGoal: a new always-written field fails here.
      expect(_big().toMap().keys.toSet(), {
        'id',
        'why',
        'endState',
        'startDay',
        'dueDay',
        'checkInWeekday',
        'ifThen',
        'status',
      });
    });

    test('the pace round-trips through the wire map', () {
      final g = paced();
      expect(g.practiceDaysPerWeek, 4);
      expect(g.sizeEstimate, 300);
      expect(g.toMap()['practiceDaysPerWeek'], 4);
      expect(g.toMap()['sizeEstimate'], 300);
      expect(BigGoal.fromMap(g.toMap()).toMap(), g.toMap());
    });

    test(
        'a paced goal holds every old key unchanged, so an older build reads it',
        () {
      final wire = paced().toMap();
      expect(wire.keys.toSet().difference(_big().toMap().keys.toSet()),
          {'practiceDaysPerWeek', 'sizeEstimate'});
      final old = _big().toMap();
      for (final key in old.keys) {
        expect(wire[key], old[key], reason: key);
      }
    });

    test('a pace value of the wrong type reads as null and never throws', () {
      final g = BigGoal.fromMap({
        ..._big().toMap(),
        'practiceDaysPerWeek': 'five',
        'sizeEstimate': 2.5,
      });
      expect(g.practiceDaysPerWeek, isNull);
      expect(g.sizeEstimate, isNull);
      expect(g.toMap().containsKey('practiceDaysPerWeek'), isFalse);
      expect(g.toMap().containsKey('sizeEstimate'), isFalse);
    });

    // Operator ruling 2026-12-17: the stored field was renamed, with no fallback read. The
    // one-off tool/migrate_practice_days.mjs moves the operator's stored goals.
    test('the old lessonsPerWeek key reads as no pace and is never written',
        () {
      final g = BigGoal.fromMap({..._big().toMap(), 'lessonsPerWeek': 4});
      expect(g.practiceDaysPerWeek, isNull);
      expect(g.toMap().containsKey('lessonsPerWeek'), isFalse);
      expect(paced().toMap().containsKey('lessonsPerWeek'), isFalse);
    });

    test('a status change keeps the pace', () {
      final g = paced().copyWith(status: GoalStatus.paused);
      expect(g.status, GoalStatus.paused);
      expect(g.practiceDaysPerWeek, 4);
      expect(g.sizeEstimate, 300);
    });

    test('the constructor takes the pace', () {
      const g = BigGoal(
        id: 'b',
        why: 'w',
        endState: 'e',
        startDay: 1,
        dueDay: 2,
        checkInWeekday: DateTime.monday,
        ifThen: IfThen(cue: 'c', action: 'a'),
        practiceDaysPerWeek: 6,
        sizeEstimate: 80,
      );
      expect(g.toMap()['practiceDaysPerWeek'], 6);
      expect(g.toMap()['sizeEstimate'], 80);
    });
  });

  // A goal that supports another (plan 2026-12-11 onboarding, Task 10, #394, End state 6).
  group('BigGoal supports', () {
    BigGoal supporting(String id, String? supports, {int due = 450}) =>
        BigGoal.fromMap({
          ..._big(id: id).toMap(),
          'dueDay': due,
          if (supports != null) 'supportsGoalId': supports,
        });

    test('an older goal with no link reads as supporting nothing', () {
      expect(BigGoal.fromMap(_big().toMap()).supportsGoalId, isNull);
    });

    test('a goal that supports nothing writes no supportsGoalId key', () {
      expect(_big().toMap().containsKey('supportsGoalId'), isFalse);
    });

    test('the link round-trips and holds every old key unchanged', () {
      final g = supporting('kanji', 'read');
      expect(g.supportsGoalId, 'read');
      final wire = g.toMap();
      expect(wire['supportsGoalId'], 'read');
      expect(BigGoal.fromMap(wire).toMap(), wire);
      final old = _big(id: 'kanji').toMap();
      expect(
          wire.keys.toSet().difference(old.keys.toSet()), {'supportsGoalId'});
      for (final key in old.keys) {
        expect(wire[key], old[key], reason: key);
      }
    });

    test('a link of the wrong type, or empty, reads as null and never throws',
        () {
      for (final bad in <Object?>[42, '', true, <String, dynamic>{}]) {
        final g = BigGoal.fromMap({..._big().toMap(), 'supportsGoalId': bad});
        expect(g.supportsGoalId, isNull, reason: '$bad');
        expect(g.toMap().containsKey('supportsGoalId'), isFalse,
            reason: '$bad');
      }
    });

    test('the constructor takes the link, and a status change keeps it', () {
      const g = BigGoal(
        id: 'b',
        why: 'w',
        endState: 'e',
        startDay: 1,
        dueDay: 2,
        checkInWeekday: DateTime.monday,
        ifThen: IfThen(cue: 'c', action: 'a'),
        supportsGoalId: 'star',
      );
      expect(g.copyWith(status: GoalStatus.paused).supportsGoalId, 'star');
      expect(g.copyWith(supportsGoalId: null).supportsGoalId, isNull);
      expect(g.copyWith(supportsGoalId: 'other').supportsGoalId, 'other');
    });

    test('the goal it supports is null for none, itself or a missing goal', () {
      final goals = [
        supporting('star', null),
        supporting('read', 'star'),
        supporting('self', 'self'),
        supporting('lost', 'gone'),
      ];
      expect(supportedGoalOf(goals[0], goals), isNull);
      expect(supportedGoalOf(goals[1], goals)?.id, 'star');
      expect(supportedGoalOf(goals[2], goals), isNull);
      expect(supportedGoalOf(goals[3], goals), isNull);
    });

    test('a new goal may support any goal on the account, due first', () {
      final goals = [
        supporting('read', 'star', due: 300),
        supporting('star', null, due: 500),
        supporting('kanji', 'read', due: 200),
      ];
      expect([for (final g in supportChoices(null, goals)) g.id],
          ['kanji', 'read', 'star']);
    });

    test('a goal may never support itself or a goal under it: no cycle', () {
      // kanji supports read, read supports star.
      final goals = [
        supporting('star', null, due: 500),
        supporting('read', 'star', due: 300),
        supporting('kanji', 'read', due: 200),
        supporting('trip', null, due: 100),
      ];
      expect([for (final g in supportChoices('star', goals)) g.id], ['trip']);
      expect([for (final g in supportChoices('read', goals)) g.id],
          ['trip', 'star']);
      expect([for (final g in supportChoices('kanji', goals)) g.id],
          ['trip', 'read', 'star']);
      expect(supportWouldCycle('star', 'kanji', goals), isTrue);
      expect(supportWouldCycle('star', 'star', goals), isTrue);
      expect(supportWouldCycle('kanji', 'star', goals), isFalse);
    });

    test('a cycle a broken save left on the account never loops', () {
      final goals = [supporting('a', 'b'), supporting('b', 'a')];
      expect(supportWouldCycle('c', 'a', goals), isFalse);
      expect(supportWouldCycle('a', 'b', goals), isTrue);
      expect([for (final g in supportChoices('c', goals)) g.id], ['a', 'b']);
    });
  });

  group('SmallGoal', () {
    test(
        'holds can-do, items, gate, roots, dates, key phrase, 3 success questions',
        () {
      final s = _small(gate: const ['greetings']);
      expect(s.canDo, startsWith('I can'));
      expect(s.itemIds, ['w:sushi', 'w:ramen', 'g:ga-suki']);
      expect(s.gate, ['greetings']);
      expect(s.roots, contains(CoreSkill.words));
      expect(s.endDay, 340);
      expect(s.milestoneDay, 338);
      expect(s.keyPhrase, 'お寿司が好きです。たかこさんは？');
      expect(s.successQuestions, hasLength(kSuccessQuestionCount));
      expect(s.ifThen, isNull,
          reason: 'the if-then is optional on a small goal');
    });

    test(
        'each measure names its judge: the app for learning, the learner for the milestone',
        () {
      final s = _small();
      expect(s.measures.map((m) => (m.kind, m.judge)), [
        (MeasureKind.learning, MeasureJudge.app),
        (MeasureKind.realWorld, MeasureJudge.learner),
      ]);
    });

    test('a measure can name a tutor or a friend as its judge', () {
      final s = SmallGoal.fromMap(_small().toMap()
        ..['measures'] = [
          {
            'kind': 'realWorld',
            'judge': 'tutor',
            'description': 'Tutor agrees'
          },
        ]);
      expect(s.measures.single.judge, MeasureJudge.tutor);
    });

    test('round-trips through its wire map, with an optional if-then', () {
      final s = _small(doneDay: 335).copyWith(
          ifThen: const IfThen(
              cue: 'Takako-san asks about lunch',
              action: 'answer with 〜が好きです'));
      final back = SmallGoal.fromMap(s.toMap());
      expect(back.toMap(), s.toMap());
      expect(back.ifThen!.cue, 'Takako-san asks about lunch');
      expect(back.doneDay, 335);
    });

    test('unknown status, judge, kind and skill values never throw', () {
      final wire = _small().toMap()
        ..['status'] = 'snoozed'
        ..['roots'] = ['words', 'reading']
        ..['measures'] = [
          {'kind': 'vibe', 'judge': 'oracle', 'description': '?'},
        ];
      final s = SmallGoal.fromMap(wire);
      expect(s.status, GoalStatus.unknown);
      expect(s.roots, {CoreSkill.words});
      expect(s.measures.single.kind, MeasureKind.unknown);
      expect(s.measures.single.judge, MeasureJudge.unknown);
      expect(s.toMap()['status'], 'snoozed');
      expect(s.toMap()['roots'], ['words', 'reading']);
      expect((s.toMap()['measures'] as List).single,
          {'kind': 'vibe', 'judge': 'oracle', 'description': '?'});
    });

    test(
        'keeps an if-then and measures read as maps not typed Map<String, dynamic>',
        () {
      final wire = _small().toMap()
        ..['ifThen'] = <Object?, Object?>{
          'cue': 'Takako-san asks about lunch',
          'action': 'answer with 〜が好きです',
        }
        ..['measures'] = <Object?>[
          <Object?, Object?>{
            'kind': 'realWorld',
            'judge': 'tutor',
            'description': 'Tutor agrees',
          },
        ];
      final s = SmallGoal.fromMap(wire);
      expect(s.ifThen, isNotNull);
      expect(s.ifThen!.cue, 'Takako-san asks about lunch');
      expect(s.ifThen!.action, 'answer with 〜が好きです');
      expect(s.measures, hasLength(1));
      expect(s.measures.single.kind, MeasureKind.realWorld);
      expect(s.measures.single.judge, MeasureJudge.tutor);
      expect(s.measures.single.description, 'Tutor agrees');
    });
  });

  group('SelfAssessment', () {
    test('holds 3 yes or not-yet answers, help, English and one feeling word',
        () {
      const a = SelfAssessment(
        smallGoalId: 'food',
        day: 336,
        answers: [SuccessAnswer.yes, SuccessAnswer.notYet, SuccessAnswer.yes],
        help: HelpLevel.aLittle,
        english: EnglishLevel.none,
        feeling: 'proud',
      );
      expect(SelfAssessment.fromMap(a.toMap()).toMap(), a.toMap());
      expect(a.answers, hasLength(kSuccessQuestionCount));
    });

    test('unknown answer values read as unknown and never throw', () {
      final a = SelfAssessment.fromMap({
        'smallGoalId': 'food',
        'day': 336,
        'answers': ['yes', 'maybe', 'notYet'],
        'help': 'loads',
        'english': 'some',
        'feeling': 'calm',
      });
      expect(a.answers[1], SuccessAnswer.unknown);
      expect(a.help, HelpLevel.unknown);
      expect(a.english, EnglishLevel.unknown);
      expect(a.toMap()['answers'], ['yes', 'maybe', 'notYet']);
      expect(a.toMap()['help'], 'loads');
      expect(a.toMap()['english'], 'some');
    });
  });

  group('skill status and gates', () {
    bool none(String _) => false;
    bool all(String _) => true;

    test('done when the self-assessment marked it done', () {
      final s = _small(doneDay: 330);
      expect(skillStatus(s, const [], leftLearning: none), SkillStatus.done);
    });

    test('locked while a gate skill is not done, with the gate it waits on',
        () {
      final greet = _small(id: 'greetings');
      final food = _small(gate: const ['greetings']);
      final goals = [greet, food];
      expect(skillStatus(food, goals, leftLearning: all), SkillStatus.locked);
      expect(openGates(food, goals), ['greetings']);
    });

    test('a gate opens when its skill is done', () {
      final greet = _small(id: 'greetings', doneDay: 320);
      final food = _small(gate: const ['greetings']);
      final goals = [greet, food];
      expect(openGates(food, goals), isEmpty);
      expect(skillStatus(food, goals, leftLearning: none), SkillStatus.growing);
    });

    test('a gate naming no known skill stays shut', () {
      final food = _small(gate: const ['missing']);
      expect(skillStatus(food, [food], leftLearning: all), SkillStatus.locked);
    });

    test('growing while any item is still in Learning', () {
      final s = _small();
      expect(skillStatus(s, [s], leftLearning: (id) => id != 'w:ramen'),
          SkillStatus.growing);
    });

    test('ready when every item has left Learning', () {
      final s = _small();
      expect(skillStatus(s, [s], leftLearning: all), SkillStatus.ready);
      expect(
          itemsPastLearning(s, leftLearning: (id) => id.startsWith('w:')), 2);
    });

    test('a skill with no items is ready, not growing', () {
      final s = _small(itemIds: const []);
      expect(skillStatus(s, [s], leftLearning: none), SkillStatus.ready);
    });
  });

  group('GoalSource', () {
    test('the empty source holds no goals (D14)', () async {
      final snap = await const EmptyGoalSource().load();
      expect(snap.isEmpty, isTrue);
      expect(snap.openSmallGoals(), isEmpty);
      expect(snap.goalItemIds(), isEmpty);
    });

    test('open small goals come nearest end date first, ties by id', () {
      final snap = GoalSnapshot(bigGoals: [
        _big()
      ], smallGoals: [
        _small(id: 'late', endDay: 360),
        _small(id: 'soonB', endDay: 330),
        _small(id: 'soonA', endDay: 330),
      ]);
      expect(
          snap.openSmallGoals().map((s) => s.id), ['soonA', 'soonB', 'late']);
    });

    test('done, locked, paused, dropped and orphan small goals are not open',
        () {
      final snap = GoalSnapshot(bigGoals: [
        _big(),
        _big(id: 'paused', status: GoalStatus.paused),
      ], smallGoals: [
        _small(id: 'open'),
        _small(id: 'done', doneDay: 310),
        _small(id: 'locked', gate: const ['open']),
        _small(id: 'small-paused', status: GoalStatus.paused),
        _small(id: 'small-dropped', status: GoalStatus.dropped),
        _small(id: 'under-paused', bigGoalId: 'paused'),
        _small(id: 'orphan', bigGoalId: 'nope'),
      ]);
      expect(snap.openSmallGoals().map((s) => s.id), ['open']);
    });

    test(
        'goal items come from open small goals, each once, nearest end date first',
        () {
      final snap = GoalSnapshot(bigGoals: [
        _big()
      ], smallGoals: [
        _small(id: 'b', endDay: 350, itemIds: const ['x', 'y']),
        _small(id: 'a', endDay: 320, itemIds: const ['y', 'z']),
        _small(id: 'c', doneDay: 300, itemIds: const ['done-item']),
      ]);
      expect(snap.goalItemIds(), ['y', 'z', 'x']);
    });
  });

  group('points', () {
    test('an item counts on the day it reaches Mastered', () {
      final s = _small();
      final pts =
          pointsForGoal(_big(), [s], masteredOn: const {'w:sushi': 320});
      expect(
          pts, [const Point(unit: 'w:sushi', day: 320, kind: PointKind.item)]);
    });

    test('a can-do counts on the day its skill is done', () {
      final s = _small(itemIds: const [], doneDay: 333);
      final pts = pointsForGoal(_big(), [s], masteredOn: const {});
      expect(pts,
          [const Point(unit: 'can-do:food', day: 333, kind: PointKind.canDo)]);
    });

    test('items known before a goal began do not count for it', () {
      final s = _small();
      final pts = pointsForGoal(_big(startDay: 300), [s],
          masteredOn: const {'w:sushi': 299, 'w:ramen': 300});
      expect(pts.map((p) => p.unit), ['w:ramen']);
    });

    test(
        'an item Mastered before the goal began is neither waiting nor counted',
        () {
      final s = _small();
      final big = _big(startDay: 300);
      const masteredOn = {'w:sushi': 299};
      expect(waitingUnits(big, [s], masteredOn: masteredOn),
          isNot(contains('w:sushi')));
      expect(pointsForGoal(big, [s], masteredOn: masteredOn).map((p) => p.unit),
          isNot(contains('w:sushi')));
    });

    test('an item in two small goals of one goal counts once', () {
      final a = _small(id: 'a', itemIds: const ['w:sushi']);
      final b = _small(id: 'b', itemIds: const ['w:sushi']);
      final pts =
          pointsForGoal(_big(), [a, b], masteredOn: const {'w:sushi': 320});
      expect(pts, hasLength(1));
    });

    test('a unit counts once across goals', () {
      final g1 = _big(id: 'g1', startDay: 300);
      final g2 = _big(id: 'g2', startDay: 310);
      final s1 = _small(id: 's1', bigGoalId: 'g1', itemIds: const ['w:sushi']);
      final s2 = _small(
          id: 's2', bigGoalId: 'g2', itemIds: const ['w:sushi', 'w:ramen']);
      final pts = pointsAcrossGoals([g1, g2], [s1, s2],
          masteredOn: const {'w:sushi': 320, 'w:ramen': 321});
      expect(pts.map((p) => p.unit), ['w:sushi', 'w:ramen']);
    });

    test(
        'across goals, a unit known before one goal still counts for the other',
        () {
      final g1 = _big(id: 'g1', startDay: 300);
      final g2 = _big(id: 'g2', startDay: 330);
      final s1 = _small(id: 's1', bigGoalId: 'g1', itemIds: const ['w:sushi']);
      final s2 = _small(id: 's2', bigGoalId: 'g2', itemIds: const ['w:sushi']);
      final pts = pointsAcrossGoals([g1, g2], [s1, s2],
          masteredOn: const {'w:sushi': 320});
      expect(
          pts, [const Point(unit: 'w:sushi', day: 320, kind: PointKind.item)]);
    });

    test('an item not yet Mastered is waiting, not counted', () {
      final s = _small();
      final pts =
          pointsForGoal(_big(), [s], masteredOn: const {'w:sushi': 320});
      expect(pts.map((p) => p.unit), isNot(contains('w:ramen')));
      expect(waitingUnits(_big(), [s], masteredOn: const {'w:sushi': 320}),
          ['w:ramen', 'g:ga-suki']);
    });

    test('points never count a small goal of another big goal', () {
      final s = _small(bigGoalId: 'other');
      expect(pointsForGoal(_big(), [s], masteredOn: const {'w:sushi': 320}),
          isEmpty);
    });
  });
}
