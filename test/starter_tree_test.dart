// The starter tree module (plan 2026-12-09 starter tree, Task 7, End state 1, D6).
//
// A made-up course and the four goals of D6: coffee with a friend (Talk with a person), the
// Little Prince (Read a book), JLPT N4 (Pass an exam) and Speak like a 5-year-old (Everyday
// talk). Each tree has no gate cycle, gates only on earlier skills, takes every tool from the
// course, ends every skill on or before the due day, and carries a key phrase in kana.

import 'package:flutter_test/flutter_test.dart';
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

/// A made-up course: word lessons 1 to 5 (lesson 2 holds a repair word), word lessons 26 to
/// 28, and grammar lessons 26 to 29 (lesson 29 has a kanji pattern).
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
  'grammar': [
    {
      'lesson': 26,
      'points': [
        {'id': 'g.tai', 'pattern': '〜たいです'},
        {'id': 'g.suki', 'pattern': '〜がすきです'},
      ],
    },
    {
      'lesson': 27,
      'points': [
        {'id': 'g.mashou', 'pattern': '～ましょう'},
      ],
    },
    {
      'lesson': 28,
      'points': [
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
      lessonsPerWeek: 5,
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
  int lessonsPerWeek = 5,
  bool Function(String itemId) leftLearning = nothingLeft,
  int dailyNew = kTeachPerDay,
  Set<String> coveredTools = const {},
}) =>
    starterTree(
      big: big,
      template: template,
      catalog: catalog,
      today: today,
      lessonsPerWeek: lessonsPerWeek,
      leftLearning: leftLearning,
      dailyNew: dailyNew,
      coveredTools: coveredTools,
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

      test('carries a key phrase in kana and a can-do to gain', () {
        for (final s in tree) {
          expect(isKana(s.draft.keyPhrase), isTrue,
              reason: '${s.key}: ${s.draft.keyPhrase}');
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
        final slow = treeOf(near, template, lessonsPerWeek: 1, dailyNew: 1);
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

    test('a grammar pattern with kanji falls back to a kana key phrase', () {
      final g29 = tree.firstWhere((s) => s.key == 'grammar-29');
      expect(g29.draft.keyPhrase, isNot(contains('下')));
      expect(isKana(g29.draft.keyPhrase), isTrue);
    });

    test('a grammar key phrase drops the wave dash and the full-width tilde',
        () {
      final byKey = {for (final s in tree) s.key: s.draft.keyPhrase};
      expect(byKey['grammar-26'], 'たいです');
      expect(byKey['grammar-27'], 'ましょう');
    });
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
      final fast = treeOf(big, template, lessonsPerWeek: 7);
      final slow = treeOf(big, template, lessonsPerWeek: 1);
      expect(fast.first.draft.endDay - fast.first.startDay, kSmallGoalMinDays);
      expect(spanFor(fresh: 6, lessonsPerWeek: 1, dailyNew: 1), 42);
      expect(
          spanFor(fresh: 6, lessonsPerWeek: 7, dailyNew: 1), kSmallGoalMinDays);
      expect(spanFor(fresh: 30, lessonsPerWeek: 2, dailyNew: 8), 14);
      expect(spanFor(fresh: 40, lessonsPerWeek: 1, dailyNew: 8), 35);
      expect(
          slow.last.draft.endDay, greaterThanOrEqualTo(fast.last.draft.endDay));
    });

    test('a slower pace through the daily limit pushes the tree later', () {
      final fast = treeOf(big, template, lessonsPerWeek: 7, dailyNew: 1);
      final slow = treeOf(big, template, lessonsPerWeek: 1, dailyNew: 1);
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
      final tree = treeOf(near, template, lessonsPerWeek: 1, dailyNew: 1);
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
      final zero = treeOf(big, template, lessonsPerWeek: 0);
      final one = treeOf(big, template, lessonsPerWeek: 1);
      expect(zero.map((s) => s.draft.endDay), one.map((s) => s.draft.endDay));
    });
  });

  group('the teach pace (#370)', () {
    List<StarterSkill> thirtyTree(int dueDay, {int? dailyNew}) => starterTree(
          big: goal('five', 'Speak like a 5-year-old.', dueDay),
          template: StarterTemplate.everydayTalk,
          catalog: thirty,
          today: today,
          lessonsPerWeek: 5,
          leftLearning: nothingLeft,
          dailyNew: dailyNew ?? kTeachPerDay,
        );

    test('a 30-item sheet at 5 lessons a week spans 21 days by default', () {
      final tree = starterTree(
        big: goal('five', 'Speak like a 5-year-old.', today + 400),
        template: StarterTemplate.everydayTalk,
        catalog: thirty,
        today: today,
        lessonsPerWeek: 5,
        leftLearning: nothingLeft,
      );
      expect(tree.single.draft.toolIds, hasLength(30));
      expect(tree.single.startDay, today);
      expect(tree.single.draft.endDay, today + 21);
      expect(spanFor(fresh: 30, lessonsPerWeek: 5, dailyNew: kTeachPerDay), 21);
      // The daily new limit would have given the shortest span.
      expect(spanFor(fresh: 30, lessonsPerWeek: 5, dailyNew: kNewPerDay),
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
      final tree = treeOf(big, template,
          coveredTools: {...lessonIds(1), ...lessonIds(2)});
      expect(tree.map((s) => s.key), ['words-3', 'words-4', 'words-5']);
      // The chain closes over the gap: words-3 gated on words-2, now on nothing.
      expect(tree.first.gate, isEmpty);
      expect(tree.first.startDay, today);
      expect(tree[1].gate, ['words-3']);
    });

    test('a skill whose tools are covered only in part stays', () {
      final some = lessonIds(1).take(5).toSet();
      final tree = treeOf(big, template, coveredTools: some);
      expect(tree.first.key, 'words-1');
      expect(tree.first.draft.toolIds, hasLength(6));
    });

    test('a gap in the middle gates the next skill on the one before it', () {
      final tree = treeOf(big, template, coveredTools: lessonIds(2));
      final byKey = {for (final s in tree) s.key: s};
      expect(byKey.keys, ['words-1', 'words-3', 'words-4', 'words-5']);
      expect(byKey['words-3']!.gate, ['words-1']);
    });

    test('a waiting skill with no tools stays', () {
      final prince = d6[1].$1;
      final all = {for (final i in catalog.items) i.id};
      final tree = treeOf(prince, StarterTemplate.readABook, coveredTools: all);
      expect(tree.map((s) => s.key), ['kanji']);
      expect(tree.single.gate, isEmpty);
    });

    test('a talk tree closes over covered topics to the story skill', () {
      final coffee = d6[0].$1;
      final full = treeOf(coffee, StarterTemplate.talkWithAPerson);
      final topics = [
        for (final s in full)
          if (s.key.startsWith('topic.')) s
      ];
      final covered = {
        for (final s in topics.skip(1)) ...s.draft.toolIds,
      };
      final tree = treeOf(coffee, StarterTemplate.talkWithAPerson,
          coveredTools: covered);
      final story = tree.singleWhere((s) => s.key == 'story');
      expect(story.gate, isNot(contains(topics[1].key)));
      expect(story.gate, contains(topics.first.key));
      expect(hasCycle(tree), isFalse);
    });
  });

  test('a proposed skill is a SmallGoalDraft named by its source sheet', () {
    final (big, template) = d6[3];
    final first = treeOf(big, template).first;
    expect(first.draft, isA<SmallGoalDraft>());
    expect(first.draft.source, 'Lesson 1 words');
  });
}
