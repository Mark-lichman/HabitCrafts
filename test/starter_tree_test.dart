// The starter tree module (plan 2026-12-09 starter tree, Task 7, End state 1, D6).
//
// A made-up course and the four goals of D6: coffee with a friend (Talk with a person), the
// Little Prince (Read a book), JLPT N4 (Pass an exam) and Speak like a 5-year-old (Everyday
// talk). Each tree has no gate cycle, gates only on earlier skills, takes every tool from the
// course, ends every skill on or before the due day, and carries a key phrase that is a short
// sentence or a pattern as written, never a word (onboarding plan 2026-12-11, Task 12, #395).
// A near due day counts the skills it left out and offers the due day that keeps them (#397).

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart'
    show kNewPerDay, kTeachPerDay;
import 'package:habit_craft/quiet_room/goals/goal_checks.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart'
    show SmallGoalDraft;
import 'package:habit_craft/quiet_room/goals/starter_tree.dart';

const int today = 20000;

Map<String, dynamic> word(String kana, String gloss) =>
    {'id': kana, 'kana': kana, 'gloss': gloss};

/// The word lessons of the made-up course.
const List<int> wordLessons = [1, 2, 3, 4, 5, 26, 27, 28];

/// Six words for word lesson [lesson], each a kana word of its own, each with its own meaning.
List<Map<String, dynamic>> wordsFor(int lesson) {
  final tail = 'あいうえおなにぬ'[wordLessons.indexOf(lesson)];
  return [
    for (final (i, k) in const ['か', 'き', 'く', 'け', 'こ', 'さ'].indexed)
      word('$k$tail', 'thing $lesson.$i'),
  ];
}

/// The example of lesson 26 too long to be a key phrase (#395).
const String longExample = 'すみませんが、この びじゅつかんの なかでは しゃしんを とらないで ください。';

/// The short example of lesson 26: it uses the word かな of word lesson 26 (#395).
const String shortExample = 'かなを よみたいです。';

/// The one practice item of lesson 27, whose say card says the whole sentence (#395).
const String practicePrompt = 'いっしょに ＿＿ましょう。';
const String practiceAnswer = 'たべ';

/// A made-up course: word lessons 1 to 5 (lesson 2 holds a repair word), word lessons 26 to
/// 28, and grammar lessons 26 to 29. Lesson 26 has a long and a short example, lesson 27 a
/// practice sentence, lesson 28 the split pattern しか〜ません with no sentence, and lesson 29
/// a kanji pattern.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
  'grammar': [
    {
      'lesson': 26,
      'points': [
        {
          'id': 'g.tai',
          'pattern': '〜たいです',
          'examples': [
            {'jp': longExample},
            {'jp': shortExample},
          ],
        },
        {'id': 'g.suki', 'pattern': '〜がすきです'},
      ],
    },
    {
      'lesson': 27,
      'points': [
        {
          'id': 'g.mashou',
          'pattern': '～ましょう',
          'practice': [
            {
              'kind': 'fill',
              'prompt': practicePrompt,
              'answer': practiceAnswer
            },
          ],
        },
      ],
    },
    {
      'lesson': 28,
      'points': [
        {'id': 'g.shika', 'pattern': 'しか〜ません'},
        {'id': 'g.nagara', 'pattern': '〜ながら'},
      ],
    },
    {
      'lesson': 29,
      'points': [
        {'id': 'g.kudasai', 'pattern': '〜て下さい'},
      ],
    },
  ],
}, {
  'lessons': [
    {'lesson': 1, 'items': wordsFor(1)},
    {
      'lesson': 2,
      'items': [...wordsFor(2), word('もういちど', 'once more')],
    },
    for (final l in [3, 4, 5, 26, 27, 28]) {'lesson': l, 'items': wordsFor(l)},
  ],
});

BigGoal goal(String id, String endState, int dueDay) => BigGoal(
      id: id,
      why: 'Because I want to.',
      endState: endState,
      startDay: today,
      dueDay: dueDay,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      practiceDaysPerWeek: 5,
      sizeEstimate: 100,
    );

/// The four goals of D6, each with the template it uses.
final d6 = <(BigGoal, StarterTemplate)>[
  (
    goal(
        'coffee', 'Talk with Takako-san over coffee in Japanese.', today + 400),
    StarterTemplate.talkWithAPerson,
  ),
  (
    goal('prince', 'Read the Little Prince in Japanese.', today + 400),
    StarterTemplate.readABook,
  ),
  (
    goal('n4', 'Pass the JLPT N4.', today + 400),
    StarterTemplate.passAnExam,
  ),
  (
    goal('five', 'Speak like a 5-year-old.', today + 400),
    StarterTemplate.everydayTalk,
  ),
];

bool nothingLeft(String id) => false;

List<StarterSkill> treeOf(
  BigGoal big,
  StarterTemplate template, {
  int practiceDaysPerWeek = 5,
  bool Function(String itemId) leftLearning = nothingLeft,
  int dailyNew = kTeachPerDay,
  List<SmallGoal> openSkills = const [],
}) =>
    starterTree(
      big: big,
      template: template,
      catalog: catalog,
      today: today,
      practiceDaysPerWeek: practiceDaysPerWeek,
      leftLearning: leftLearning,
      dailyNew: dailyNew,
      openSkills: openSkills,
    );

/// An open skill of the goal: [id] holds [tools], ends on [endDay] and waits on [gate].
SmallGoal openSkill(String id, Iterable<String> tools,
        {int endDay = today + 30, List<String> gate = const []}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'goal',
      canDo: 'I can do $id.',
      itemIds: tools.toList(),
      gate: gate,
      startDay: today,
      endDay: endDay,
      milestoneDay: endDay,
      keyPhrase: 'か',
      successQuestions: const ['a', 'b', 'c'],
    );

/// A one-lesson course of 30 kana words (#370).
final thirty = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    {
      'lesson': 1,
      'items': [
        for (final a in const ['か', 'き', 'く', 'け', 'こ'])
          for (final b in const ['あ', 'い', 'う', 'え', 'お', 'な'])
            word('$a$b', 'thing $a$b'),
      ],
    },
  ],
});

/// The ids of word lesson [lesson] in the made-up course.
Set<String> lessonIds(int lesson) => {
      for (final i in catalog.items)
        if (i.lesson == lesson) i.id
    };

/// Whether the gates of [skills] hold a cycle: a walk along gates that comes back.
bool hasCycle(List<StarterSkill> skills) {
  final byKey = {for (final s in skills) s.key: s};
  final done = <String>{};
  bool visit(String key, Set<String> path) {
    if (path.contains(key)) return true;
    if (done.contains(key)) return false;
    final next = {...path, key};
    for (final g in byKey[key]?.gate ?? const <String>[]) {
      if (visit(g, next)) return true;
    }
    done.add(key);
    return false;
  }

  return skills.any((s) => visit(s.key, {}));
}

void main() {
  test('the four templates, in order, with ids the goals diagram can name', () {
    expect(StarterTemplate.values.map((t) => t.id), [
      'talkWithAPerson',
      'readABook',
      'passAnExam',
      'everydayTalk',
    ]);
    expect(StarterTemplate.values.map((t) => t.label), [
      'Talk with a person',
      'Read a book',
      'Pass an exam',
      'Everyday talk',
    ]);
  });

  test('isKana takes kana phrases only', () {
    expect(isKana('もういちど おねがいします'), isTrue);
    expect(isKana('コーヒー'), isTrue);
    expect(isKana('〜たいです'), isTrue);
    expect(isKana('〜て下さい'), isFalse);
    expect(isKana('mou ichido'), isFalse);
    expect(isKana(''), isFalse);
    expect(isKana('〜'), isFalse);
  });

  for (final (big, template) in d6) {
    group('${big.id} (${template.label})', () {
      late List<StarterSkill> tree;
      setUp(() => tree = treeOf(big, template));

      test('proposes skills, the first with no gate', () {
        expect(tree, isNotEmpty);
        expect(tree.first.gate, isEmpty);
      });

      test('has no gate cycle and gates only on earlier skills', () {
        expect(hasCycle(tree), isFalse);
        for (final (i, s) in tree.indexed) {
          final earlier = {for (final e in tree.take(i)) e.key};
          expect(earlier, containsAll(s.gate), reason: s.key);
        }
        expect(tree.skip(1).where((s) => s.gate.isNotEmpty), isNotEmpty,
            reason: 'a later skill gates on an earlier one');
      });

      test('keys are unique', () {
        expect(tree.map((s) => s.key).toSet().length, tree.length);
      });

      test('takes every tool from the course', () {
        for (final s in tree) {
          for (final id in s.draft.toolIds) {
            expect(catalog.byId(id), isNotNull, reason: '${s.key}: $id');
          }
        }
      });

      test('ends every skill on or before the due day, 2 to 6 weeks each', () {
        for (final s in tree) {
          expect(s.startDay, greaterThanOrEqualTo(today), reason: s.key);
          expect(s.draft.endDay, lessThanOrEqualTo(big.dueDay), reason: s.key);
          final span = s.draft.endDay - s.startDay;
          expect(span, inInclusiveRange(kSmallGoalMinDays, kSmallGoalMaxDays),
              reason: s.key);
          expect(s.draft.milestoneDay, s.draft.endDay, reason: s.key);
        }
      });

      test('a gated skill starts once its gates end', () {
        final byKey = {for (final s in tree) s.key: s};
        for (final s in tree) {
          for (final g in s.gate) {
            expect(s.startDay, greaterThanOrEqualTo(byKey[g]!.draft.endDay),
                reason: '${s.key} after $g');
          }
        }
      });

      test(
          'carries a key phrase, a sentence or a pattern as written, never a '
          'word and never a pattern with its 〜 cut (#395), and a can-do to gain',
          () {
        final words = {
          for (final i in catalog.items)
            if (i.kind == ItemKind.word) i.title
        };
        for (final s in tree) {
          final phrase = s.draft.keyPhrase;
          final titles = [
            for (final id in s.draft.toolIds) catalog.byId(id)!.title
          ];
          expect(isKeyPhraseSentence(phrase) || titles.contains(phrase), isTrue,
              reason: '${s.key}: $phrase');
          expect(words, isNot(contains(phrase)), reason: '${s.key}: $phrase');
          for (final t in titles.where((t) => RegExp('[〜～]').hasMatch(t))) {
            expect(phrase, isNot(t.replaceAll(RegExp('[〜～]'), '').trim()),
                reason: '${s.key}: $phrase');
          }
          expect(checkApproach(s.draft.canDo).outcome, CheckOutcome.pass,
              reason: s.draft.canDo);
          expect(s.draft.successQuestions, hasLength(kSuccessQuestionCount));
        }
      });

      test('every skill with tools is ready to save', () {
        for (final s in tree.where((s) => s.waitsFor == null)) {
          expect(s.draft.complete, isTrue, reason: s.key);
        }
      });

      test('the same inputs give the same tree', () {
        final again = treeOf(big, template);
        expect(again.map((s) => s.key), tree.map((s) => s.key));
        expect(
            again.map((s) => s.draft.endDay), tree.map((s) => s.draft.endDay));
      });

      test('every skill roots in Conversation, as a hand-made skill does', () {
        for (final s in tree) {
          expect(s.roots, contains(CoreSkill.conversation), reason: s.key);
        }
      });

      test('a due day 60 days away cuts the tree to the skills that fit', () {
        final near = goal(big.id, big.endState, today + 60);
        final cut = treeOf(near, template);
        expect(cut, isNotEmpty);
        expect(cut.length, lessThan(tree.length));
        final kept = {for (final s in cut) s.key};
        for (final s in cut) {
          expect(s.draft.endDay, lessThanOrEqualTo(near.dueDay), reason: s.key);
          expect(kept, containsAll(s.gate), reason: s.key);
        }
      });

      test('a first skill that runs past a near due day ends on it', () {
        final near = goal(big.id, big.endState, today + 30);
        final slow =
            treeOf(near, template, practiceDaysPerWeek: 1, dailyNew: 1);
        expect(slow, isNotEmpty);
        expect(slow.first.draft.endDay, today + 30);
      });
    });
  }

  group('Talk with a person: the coffee tree', () {
    final (big, template) = d6[0];
    final tree = treeOf(big, template);
    final byKey = {for (final s in tree) s.key: s};

    test('4 topic skills, a repair skill, a story skill and an advice skill',
        () {
      expect(tree.map((s) => s.key), [
        'topic.words-1',
        'topic.words-2',
        'topic.words-3',
        'topic.words-4',
        'repair',
        'story',
        'advice',
      ]);
    });

    test('the topics and the repair skill have no gate', () {
      for (final k in [
        'topic.words-1',
        'topic.words-2',
        'topic.words-3',
        'topic.words-4',
        'repair'
      ]) {
        expect(byKey[k]!.gate, isEmpty, reason: k);
      }
    });

    test('story gates on the topics and the repair skill, advice on story', () {
      expect(byKey['story']!.gate, [
        'topic.words-1',
        'topic.words-2',
        'topic.words-3',
        'topic.words-4',
        'repair',
      ]);
      expect(byKey['advice']!.gate, ['story']);
    });

    test('the repair skill uses the repair word of the course', () {
      expect(byKey['repair']!.draft.toolIds, ['もういちど']);
      expect(byKey['repair']!.draft.keyPhrase, kRepairKeyPhrase);
    });

    test('a topic does not reuse the repair word', () {
      expect(byKey['topic.words-2']!.draft.toolIds, isNot(contains('もういちど')));
    });

    test('story and advice take the first grammar sheets', () {
      expect(byKey['story']!.draft.toolIds, ['g.tai', 'g.suki']);
      expect(byKey['advice']!.draft.toolIds, ['g.mashou']);
    });

    test('roots: words for a topic, conversation for every talk skill', () {
      expect(byKey['topic.words-1']!.roots,
          {CoreSkill.words, CoreSkill.conversation});
      expect(
          byKey['story']!.roots, {CoreSkill.grammar, CoreSkill.conversation});
    });

    test('skills run one after another from today', () {
      expect(tree.first.startDay, today);
      for (var i = 1; i < tree.length; i++) {
        expect(tree[i].startDay, tree[i - 1].draft.endDay);
      }
    });
  });

  group('Read a book: the Little Prince tree', () {
    final (big, template) = d6[1];
    final tree = treeOf(big, template);

    test('kana reading first, then a waiting kanji skill gated on it', () {
      expect(tree[0].key, 'kana');
      expect(tree[0].gate, isEmpty);
      expect(tree[0].roots, contains(CoreSkill.words));
      final kanji = tree.firstWhere((s) => s.key == 'kanji');
      expect(kanji.gate, ['kana']);
      expect(kanji.waitsFor, kKanjiWaitLine);
      expect(kanji.draft.toolIds, isEmpty);
      expect(kanji.roots, contains(CoreSkill.kanji));
      expect(kanji.startDay, tree[0].draft.endDay);
    });

    test(
        'word and grammar sheets in lesson order, each gated on the one before',
        () {
      final chain = tree.where((s) => s.key != 'kanji').toList();
      expect(chain.map((s) => s.key), [
        'kana',
        'words-2',
        'words-3',
        'words-4',
        'words-5',
        'words-26',
        'grammar-26',
        'words-27',
        'grammar-27',
        'words-28',
        'grammar-28',
        'grammar-29',
      ]);
      for (var i = 1; i < chain.length; i++) {
        expect(chain[i].gate, [chain[i - 1].key]);
      }
    });

    test('a grammar skill takes the first short example of its sheet (#395)',
        () {
      final byKey = {for (final s in tree) s.key: s.draft.keyPhrase};
      expect(byKey['grammar-26'], shortExample);
      expect(byKey['grammar-26'], isNot(longExample));
    });

    test('a grammar skill with no example takes a say card sentence (#395)',
        () {
      final byKey = {for (final s in tree) s.key: s.draft.keyPhrase};
      expect(
          byKey['grammar-27'], wholeSentence(practicePrompt, practiceAnswer));
      expect(isKeyPhraseSentence(byKey['grammar-27']!), isTrue);
    });

    test(
        'a grammar skill with no sentence takes its pattern as written, never '
        'with its 〜 cut (#395)', () {
      final byKey = {for (final s in tree) s.key: s.draft.keyPhrase};
      expect(byKey['grammar-28'], 'しか〜ません');
      expect(byKey['grammar-28'], isNot('しかません'));
      expect(byKey['grammar-29'], '〜て下さい');
    });

    test(
        "a word skill takes a sentence of its lesson's grammar that uses its "
        'words, else the stock phrase, never a word (#395)', () {
      final byKey = {for (final s in tree) s.key: s.draft.keyPhrase};
      expect(byKey['words-26'], shortExample);
      expect(byKey['words-27'], kWordsKeyPhrase);
      // Lesson 1 has no grammar, so kana reading keeps its own phrase.
      expect(byKey['kana'], kKanaKeyPhrase);
    });
  });

  test('isKeyPhraseSentence takes short kana sentences only (#395)', () {
    expect(isKeyPhraseSentence('かなを よみたいです。'), isTrue);
    expect(isKeyPhraseSentence(' もう いちど '), isTrue);
    expect(isKeyPhraseSentence('みます'), isFalse, reason: 'a single word');
    expect(isKeyPhraseSentence('しかません'), isFalse);
    expect(isKeyPhraseSentence('しか〜 ません'), isFalse, reason: 'a 〜 mark');
    expect(isKeyPhraseSentence('ここで ＿＿ ください。'), isFalse, reason: 'a blank');
    expect(isKeyPhraseSentence('ほんを 読みます'), isFalse, reason: 'kanji');
    expect(isKeyPhraseSentence(longExample), isFalse, reason: 'too long');
  });

  group('Pass an exam: the JLPT N4 tree', () {
    final (big, template) = d6[2];
    final tree = treeOf(big, template);

    test('lessons 26 to 50 only, words then grammar, plus a listening skill',
        () {
      expect(tree.map((s) => s.key), [
        'words-26',
        'listening',
        'grammar-26',
        'words-27',
        'grammar-27',
        'words-28',
        'grammar-28',
        'grammar-29',
      ]);
    });

    test('the listening skill is a second root of hear-card words', () {
      final listening = tree.firstWhere((s) => s.key == 'listening');
      expect(listening.gate, isEmpty);
      expect(listening.roots, contains(CoreSkill.listening));
      expect(listening.draft.toolIds, isNotEmpty);
      for (final id in listening.draft.toolIds) {
        final item = catalog.byId(id)!;
        expect(item.lesson, inInclusiveRange(26, 50));
        expect(item.probes.any((p) => p.id == kWordHearId), isTrue);
      }
    });

    test('the sheet chain skips the listening skill in its gates', () {
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey['grammar-26']!.gate, ['words-26']);
      expect(byKey['grammar-29']!.gate, ['grammar-28']);
    });

    test('each grammar skill has a key phrase of its own grammar (#395)', () {
      final phrases = [
        for (final s in tree)
          if (s.key.startsWith('grammar-')) s.draft.keyPhrase
      ];
      expect(phrases, hasLength(4));
      expect(phrases.toSet(), hasLength(4));
      expect(phrases, isNot(contains(kGrammarKeyPhrase)));
    });
  });

  group('what the due day leaves out (#397)', () {
    final (_, template) = d6[3];
    final full = treeOf(goal('five', 'Speak like a 5-year-old.', today + 400),
        StarterTemplate.everydayTalk);

    StarterProposal proposal(int dueDay) => proposeStarterTree(
          big: goal('five', 'Speak like a 5-year-old.', dueDay),
          template: template,
          catalog: catalog,
          today: today,
          practiceDaysPerWeek: 5,
          leftLearning: nothingLeft,
        );

    test('a near due day counts the skills it left out, gated ones too', () {
      final near = proposal(today + 40);
      expect(near.skills.map((s) => s.key), ['words-1', 'words-2']);
      // words-3 ends past the due day with under 2 weeks left; words-4 and words-5 wait on it.
      expect(near.leftOut, 3);
      expect(near.leftOut, full.length - near.skills.length);
    });

    test('it offers the due day that keeps every skill', () {
      final near = proposal(today + 40);
      expect(near.dueDayForAll, full.last.draft.endDay);
      final later = proposal(near.dueDayForAll!);
      expect(later.skills.map((s) => s.key), full.map((s) => s.key));
      expect(later.skills.map((s) => s.draft.endDay),
          full.map((s) => s.draft.endDay));
      expect(later.leftOut, 0);
      expect(later.dueDayForAll, isNull);
    });

    // The Dart VM keeps 64-bit shifts, so only this range check can see a sentinel that the web
    // build turns into 0 (a shift past 31 bits).
    test('the no-due-day sentinel is the same number on the web and the phone',
        () {
      expect(kNoDueDay, lessThanOrEqualTo(0x7fffffff));
      expect(kNoDueDay, greaterThan(full.last.draft.endDay));
      // 100 years past today, in days: no tree of the course ends later.
      expect(kNoDueDay, greaterThan(today + 36525));
    });

    test('a due day under 2 weeks after the last start leaves one skill out',
        () {
      final tight = proposal(full.last.startDay + kSmallGoalMinDays - 1);
      expect(tight.skills, hasLength(full.length - 1));
      expect(tight.leftOut, 1);
      expect(tight.dueDayForAll, full.last.draft.endDay);
    });

    test('starterTree gives the proposal\'s skills', () {
      final near = proposal(today + 40);
      final tree = treeOf(
          goal('five', 'Speak like a 5-year-old.', today + 40), template);
      expect(tree.map((s) => s.key), near.skills.map((s) => s.key));
    });
  });

  group('Everyday talk: the Speak like a 5-year-old tree', () {
    final (big, template) = d6[3];
    final tree = treeOf(big, template);

    test('the word sheets of lessons 1 to 25, each with a spoken can-do', () {
      expect(tree.map((s) => s.key),
          ['words-1', 'words-2', 'words-3', 'words-4', 'words-5']);
      for (final s in tree) {
        expect(s.draft.canDo, contains('say'));
        expect(s.roots, containsAll({CoreSkill.words, CoreSkill.conversation}));
      }
    });
  });

  group('the pace and the due day', () {
    final (big, template) = d6[3];

    test('a sheet whose items are all past Learning is left out', () {
      final known = {
        for (final i in catalog.items)
          if (i.lesson == 1) i.id
      };
      final tree = treeOf(big, template, leftLearning: known.contains);
      expect(tree.map((s) => s.key), isNot(contains('words-1')));
      expect(tree.first.key, 'words-2');
      expect(tree.first.gate, isEmpty);
      expect(tree[1].gate, ['words-2']);
    });

    test('a sheet with one item still in Learning stays', () {
      final ids = [
        for (final i in catalog.items)
          if (i.lesson == 1) i.id
      ];
      final known = ids.skip(1).toSet();
      final tree = treeOf(big, template, leftLearning: known.contains);
      expect(tree.first.key, 'words-1');
    });

    test('a slower pace gives a big sheet a longer span', () {
      final fast = treeOf(big, template, practiceDaysPerWeek: 7);
      final slow = treeOf(big, template, practiceDaysPerWeek: 1);
      expect(fast.first.draft.endDay - fast.first.startDay, kSmallGoalMinDays);
      expect(spanFor(fresh: 6, practiceDaysPerWeek: 1, dailyNew: 1), 42);
      expect(spanFor(fresh: 6, practiceDaysPerWeek: 7, dailyNew: 1),
          kSmallGoalMinDays);
      expect(spanFor(fresh: 30, practiceDaysPerWeek: 2, dailyNew: 8), 14);
      expect(spanFor(fresh: 40, practiceDaysPerWeek: 1, dailyNew: 8), 35);
      expect(
          slow.last.draft.endDay, greaterThanOrEqualTo(fast.last.draft.endDay));
    });

    test('a slower pace through the daily limit pushes the tree later', () {
      final fast = treeOf(big, template, practiceDaysPerWeek: 7, dailyNew: 1);
      final slow = treeOf(big, template, practiceDaysPerWeek: 1, dailyNew: 1);
      expect(slow.first.draft.endDay, greaterThan(fast.first.draft.endDay));
    });

    test('a near due day keeps only the skills that fit', () {
      final near = goal('five', 'Speak like a 5-year-old.', today + 40);
      final tree = treeOf(near, template);
      expect(tree.map((s) => s.key), ['words-1', 'words-2']);
      for (final s in tree) {
        expect(s.draft.endDay, lessThanOrEqualTo(near.dueDay));
      }
    });

    test('a skill that runs past the due day ends on it, if 2 weeks remain',
        () {
      final near = goal('five', 'Speak like a 5-year-old.', today + 30);
      final tree = treeOf(near, template, practiceDaysPerWeek: 1, dailyNew: 1);
      expect(tree.map((s) => s.key), ['words-1']);
      expect(tree.single.draft.endDay, today + 30);
    });

    test('a skill that cannot get 2 weeks before the due day is left out', () {
      final near = goal('five', 'Speak like a 5-year-old.', today + 27);
      expect(treeOf(near, template).map((s) => s.key), ['words-1']);
    });

    test('a due day under 2 weeks away gives no skills', () {
      for (final (_, t) in d6) {
        final soon = goal('soon', 'Soon.', today + kSmallGoalMinDays - 1);
        expect(treeOf(soon, t), isEmpty, reason: t.id);
      }
    });

    test('a pace out of range reads as the nearest pace', () {
      final zero = treeOf(big, template, practiceDaysPerWeek: 0);
      final one = treeOf(big, template, practiceDaysPerWeek: 1);
      expect(zero.map((s) => s.draft.endDay), one.map((s) => s.draft.endDay));
    });
  });

  group('the teach pace (#370)', () {
    List<StarterSkill> thirtyTree(int dueDay, {int? dailyNew}) => starterTree(
          big: goal('five', 'Speak like a 5-year-old.', dueDay),
          template: StarterTemplate.everydayTalk,
          catalog: thirty,
          today: today,
          practiceDaysPerWeek: 5,
          leftLearning: nothingLeft,
          dailyNew: dailyNew ?? kTeachPerDay,
        );

    test(
        'a 30-item sheet at 5 days a week of practice spans 21 days by default',
        () {
      final tree = starterTree(
        big: goal('five', 'Speak like a 5-year-old.', today + 400),
        template: StarterTemplate.everydayTalk,
        catalog: thirty,
        today: today,
        practiceDaysPerWeek: 5,
        leftLearning: nothingLeft,
      );
      expect(tree.single.draft.toolIds, hasLength(30));
      expect(tree.single.startDay, today);
      expect(tree.single.draft.endDay, today + 21);
      expect(spanFor(fresh: 30, practiceDaysPerWeek: 5, dailyNew: kTeachPerDay),
          21);
      // The daily new limit would have given the shortest span.
      expect(spanFor(fresh: 30, practiceDaysPerWeek: 5, dailyNew: kNewPerDay),
          kSmallGoalMinDays);
    });

    test('the due day still holds at the teach pace', () {
      expect(thirtyTree(today + 21).single.draft.endDay, today + 21);
      expect(thirtyTree(today + 20).single.draft.endDay, today + 20);
      expect(thirtyTree(today + kSmallGoalMinDays - 1), isEmpty);
    });
  });

  group('no repeat skills (#373)', () {
    final (big, template) = d6[3];

    test('a skill whose tools an open skill covers whole is left out', () {
      final tree = treeOf(big, template, openSkills: [
        openSkill('old-1', lessonIds(1), endDay: today + 20),
        openSkill('old-2', lessonIds(2), endDay: today + 30),
      ]);
      expect(tree.map((s) => s.key), ['words-3', 'words-4', 'words-5']);
      // words-3 waited on words-2, which old-2 covers, so it waits on old-2 (#376), and on
      // words-2's own gate, words-1, which old-1 covers (#382).
      expect(tree.first.gate, ['old-2', 'old-1']);
      expect(tree.first.startDay, today + 31);
      expect(tree[1].gate, ['words-3']);
      expect(tree[1].startDay, tree.first.draft.endDay);
    });

    test(
        'a kept skill gated on a covered skill gates on the existing id and '
        'starts the day after its end day (#376)', () {
      for (final end in [today - 5, today + 3, today + 60]) {
        final tree = treeOf(big, template,
            openSkills: [openSkill('old', lessonIds(1), endDay: end)]);
        final next = tree.first;
        expect(next.key, 'words-2', reason: '$end');
        expect(next.gate, ['old'], reason: '$end');
        expect(next.startDay, end + 1 > today ? end + 1 : today,
            reason: '$end');
        expect(next.draft.endDay, greaterThan(next.startDay));
      }
    });

    test('a covered skill past the due day leaves out what waits on it', () {
      final short = goal('five', 'Speak like a 5-year-old.', today + 40);
      final tree = treeOf(short, template, openSkills: [
        openSkill('old', lessonIds(1), endDay: short.dueDay - 5),
      ]);
      expect(tree, isEmpty);
    });

    test('a skill whose tools are covered only in part stays', () {
      final some = lessonIds(1).take(5).toSet();
      final tree = treeOf(big, template, openSkills: [openSkill('old', some)]);
      expect(tree.first.key, 'words-1');
      expect(tree.first.gate, isEmpty);
      expect(tree.first.startDay, today);
      expect(tree.first.draft.toolIds, hasLength(6));
    });

    test('a gap in the middle gates the next skill on the covering skill', () {
      final tree = treeOf(big, template,
          openSkills: [openSkill('old', lessonIds(2), endDay: today + 50)]);
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey.keys, ['words-1', 'words-3', 'words-4', 'words-5']);
      expect(byKey['words-1']!.gate, isEmpty);
      // words-2's own gate, words-1, carries through to words-3 (#382).
      expect(byKey['words-3']!.gate, ['old', 'words-1']);
      expect(byKey['words-3']!.startDay, today + 51);
    });

    test(
        'a kept skill gated on a left-out skill also gates on the left-out '
        "skill's own gate (#382)", () {
      // A is words-1, B is words-2 (left out, old covers it), C is words-3.
      final tree = treeOf(big, template,
          openSkills: [openSkill('old', lessonIds(2), endDay: today + 5)]);
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey.keys, ['words-1', 'words-3', 'words-4', 'words-5']);
      expect(byKey['words-3']!.gate, ['old', 'words-1']);
      // C starts no earlier than A ends, though old ends sooner.
      expect(byKey['words-3']!.startDay,
          greaterThanOrEqualTo(byKey['words-1']!.draft.endDay));
      expect(byKey['words-3']!.startDay, greaterThan(today + 5));
      expect(hasCycle(tree), isFalse);
    });

    test('a chain of two left-out skills carries the first one\'s gate (#382)',
        () {
      // words-2 and words-3 are left out, so words-4 gates on both covering skills and on
      // words-1, the gate of the first left-out skill.
      final tree = treeOf(big, template, openSkills: [
        openSkill('old-2', lessonIds(2), endDay: today + 5),
        openSkill('old-3', lessonIds(3), endDay: today + 6),
      ]);
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey.keys, ['words-1', 'words-4', 'words-5']);
      expect(byKey['words-4']!.gate, ['old-3', 'old-2', 'words-1']);
      expect(byKey['words-4']!.startDay,
          greaterThanOrEqualTo(byKey['words-1']!.draft.endDay));
    });

    test(
        'a skill gated on a left-out sheet that has left Learning still gates '
        'as before', () {
      final known = lessonIds(2);
      final tree = treeOf(big, template,
          leftLearning: known.contains,
          openSkills: [openSkill('old', lessonIds(5), endDay: today + 90)]);
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey.keys, ['words-1', 'words-3', 'words-4']);
      expect(byKey['words-3']!.gate, ['words-1']);
      expect(byKey['words-3']!.startDay, byKey['words-1']!.draft.endDay);
    });

    test('a waiting skill with no tools stays, gated on the covering skill',
        () {
      final prince = d6[1].$1;
      final all = {for (final i in catalog.items) i.id};
      final tree = treeOf(prince, StarterTemplate.readABook,
          openSkills: [openSkill('old', all, endDay: today + 10)]);
      expect(tree.map((s) => s.key), ['kanji']);
      expect(tree.single.gate, ['old']);
      expect(tree.single.startDay, today + 11);
    });

    test('a second Read a book tree shows no kanji waiting skill (#377)', () {
      final prince = d6[1].$1;
      final first = treeOf(prince, StarterTemplate.readABook);
      expect(first.map((s) => s.key), contains('kanji'));
      final kanjiOpen = openSkill('old-kanji', const [],
          gate: const ['old-kana', kKanjiItemsGate]);
      final second =
          treeOf(prince, StarterTemplate.readABook, openSkills: [kanjiOpen]);
      expect(second.map((s) => s.key), isNot(contains('kanji')));
      expect(second.map((s) => s.key), [
        for (final s in first)
          if (s.key != 'kanji') s.key
      ]);
      // An open skill that waits on no kanji items leaves the kanji skill in.
      final other = treeOf(prince, StarterTemplate.readABook, openSkills: [
        openSkill('other', const ['かう'])
      ]);
      expect(other.map((s) => s.key), contains('kanji'));
    });

    test('a talk tree closes over covered topics to the story skill', () {
      final coffee = d6[0].$1;
      final full = treeOf(coffee, StarterTemplate.talkWithAPerson);
      final topics = [
        for (final s in full)
          if (s.key.startsWith('topic.')) s
      ];
      final open = [
        for (final s in topics.skip(1))
          openSkill('old-${s.key}', s.draft.toolIds),
      ];
      final tree =
          treeOf(coffee, StarterTemplate.talkWithAPerson, openSkills: open);
      final story = tree.singleWhere((s) => s.key == 'story');
      expect(story.gate, isNot(contains(topics[1].key)));
      expect(story.gate, contains(topics.first.key));
      for (final o in open) {
        expect(story.gate, contains(o.id));
      }
      expect(hasCycle(tree), isFalse);
    });
  });

  test('a proposed skill is a SmallGoalDraft named by its source sheet', () {
    final (big, template) = d6[3];
    final first = treeOf(big, template).first;
    expect(first.draft, isA<SmallGoalDraft>());
    expect(first.draft.source, 'Lesson 1 words');
  });

  group('starter lessons use the starter label (#417)', () {
    // Starter lessons -19 and 0 and course lesson 3, two kana words each.
    final mixed = ItemCatalog.fromDocs({
      'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
    }, {
      'lessons': [
        {
          'lesson': -19,
          'items': [word('かき', 'persimmon'), word('きく', 'chrysanthemum')],
        },
        {
          'lesson': 0,
          'items': [word('くつ', 'shoes'), word('けさ', 'this morning')],
        },
        {
          'lesson': 3,
          'items': [word('こい', 'carp'), word('さけ', 'salmon')],
        },
        {
          'lesson': 30,
          'items': [word('しお', 'salt'), word('すし', 'sushi')],
        },
      ],
    });
    List<StarterSkill> mixedTree(StarterTemplate template) => starterTree(
          big: goal('mixed', 'Talk with Takako-san over coffee.', today + 400),
          template: template,
          catalog: mixed,
          today: today,
          practiceDaysPerWeek: 5,
          leftLearning: nothingLeft,
        );

    test('Talk with a person names starter lessons by the starter label', () {
      final byKey = {
        for (final s in mixedTree(StarterTemplate.talkWithAPerson)) s.key: s
      };
      expect(byKey['topic.words--19']!.draft.canDo,
          'I can chat about the topics of Starter lesson 1 in a talk.');
      expect(byKey['topic.words--19']!.draft.source, 'Starter lesson 1 words');
      expect(byKey['topic.words-0']!.draft.canDo,
          'I can chat about the topics of Starter lesson 20 in a talk.');
      expect(byKey['topic.words-0']!.draft.source, 'Starter lesson 20 words');
      expect(byKey['topic.words-3']!.draft.canDo,
          'I can chat about the topics of lesson 3 in a talk.');
      expect(byKey['topic.words-3']!.draft.source, 'Lesson 3 words');
    });

    test('Read a book names starter lessons by the starter label', () {
      final byKey = {
        for (final s in mixedTree(StarterTemplate.readABook)) s.key: s
      };
      expect(byKey['kana']!.draft.canDo,
          'I can read the words of Starter lesson 1 aloud from kana.');
      expect(byKey['kana']!.draft.source, 'Starter lesson 1 words');
      expect(byKey['words-0']!.draft.canDo,
          'I can read the words of Starter lesson 20 on a page of the book.');
      expect(byKey['words-3']!.draft.canDo,
          'I can read the words of lesson 3 on a page of the book.');
      expect(byKey['words-3']!.draft.source, 'Lesson 3 words');
    });

    test('Everyday talk names a course lesson by the shared label', () {
      final byKey = {
        for (final s in mixedTree(StarterTemplate.everydayTalk)) s.key: s
      };
      expect(byKey['words-3']!.draft.canDo,
          'I can say the words of lesson 3 out loud in an everyday talk.');
      expect(byKey['words-3']!.draft.source, 'Lesson 3 words');
    });

    test('Pass an exam names a course lesson by the shared label', () {
      final byKey = {
        for (final s in mixedTree(StarterTemplate.passAnExam)) s.key: s
      };
      expect(byKey['words-30']!.draft.canDo,
          'I can answer exam questions on the words of lesson 30.');
      expect(byKey['words-30']!.draft.source, 'Lesson 30 words');
    });

    test('no can-do or source line prints a raw starter lesson number', () {
      for (final template in StarterTemplate.values) {
        for (final s in mixedTree(template)) {
          expect(s.draft.canDo, isNot(contains('-19')), reason: s.key);
          expect(s.draft.canDo, isNot(contains('lesson 0')), reason: s.key);
          expect(s.draft.source ?? '', isNot(contains('-19')), reason: s.key);
          expect(s.draft.source ?? '', isNot(contains('Lesson 0')),
              reason: s.key);
        }
      }
    });
  });
}
