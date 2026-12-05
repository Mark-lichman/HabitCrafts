// Tests for formats and per-format credit (plan 2026-11-30, Task 2, End state 2).
//
// Every template this build writes names one of the 4 formats: pick, hear, say, write. A
// right answer without help earns one credit in its format, at most once per format per local
// day. A hint, "Look at lesson N" and a reveal earn nothing and are never a miss. "Show
// English" is free in write and say, and voids the credit in pick. The catalog here is a small
// made-up course, never the shipped lesson files (D4).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';

int _seq = 0;

Attempt _a({
  String item = 'w1',
  String template = 'typed',
  int day = 0,
  Grade grade = Grade.clear,
  int hint = 0,
  bool revealed = false,
  bool selfGraded = false,
  bool lookedAtLesson = false,
  bool englishShown = false,
  bool spokenClose = false,
  Source source = Source.review,
}) {
  _seq++;
  return Attempt(
    itemId: item,
    probeId: 'p$_seq',
    template: template,
    production: false,
    selfGraded: selfGraded,
    atUtc: DateTime.utc(2026, 1, 1, 12).add(Duration(days: day)),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: hint,
    revealed: revealed,
    wasDue: true,
    source: source,
    sessionId: 's$day',
    spokenClose: spokenClose,
    lookedAtLesson: lookedAtLesson,
    englishShown: englishShown,
  );
}

/// A small made-up course: one grammar point, one particle, one word, one verb, one pair
/// and one table row.
ItemCatalog _catalog() => ItemCatalog.fromDocs({
      'conjugation': {
        'forms': ['te'],
        'verbs': [
          {'dictionary': 'かく', 'group': 1, 'te': 'かいて'},
        ],
      },
      'grammar': [
        {
          'lesson': 1,
          'points': [
            {
              'id': 'made.L1.1',
              'pattern': '〜んです',
              'practice': [
                {'kind': 'fill', 'prompt': 'あした＿', 'answer': 'なんです'},
                {'kind': 'choose', 'prompt': 'あした＿', 'answer': 'なんです'},
              ],
              'examples': [
                {'jp': 'あしたなんです'},
              ],
            },
          ],
        },
      ],
      'particles': [
        {
          'id': 'made.particle.1',
          'expression': 'のに',
          'cloze': {'prompt': 'やくそくした＿', 'answer': 'のに'},
        },
      ],
      'pairs': [
        {'intransitive': 'あく', 'transitive': 'あける'},
      ],
      'catalog': [
        {'id': 'made.pair.1', 'type': 'verb_pair', 'title': 'あく / あける'},
      ],
      'reference': [
        {
          'id': 'num',
          'title': 'Numbers',
          'rows': ['1'],
          'cells': [
            {'row': '1', 'col': 'つ', 'reading': 'ひとつ', 'mark': 'regular'},
          ],
        },
      ],
    }, {
      'lessons': [
        {
          'lesson': 1,
          'items': [
            {'id': 'w1', 'kana': 'いぬ', 'gloss': 'dog'},
          ],
        },
      ],
    });

void main() {
  group('formats', () {
    test('every template this build writes names its format', () {
      final expected = {
        'fill': AttemptFormat.write,
        'cloze': AttemptFormat.write,
        'typed': AttemptFormat.write,
        'conjugate': AttemptFormat.write,
        'choose': AttemptFormat.pick,
        'card': AttemptFormat.pick,
        'transitive': AttemptFormat.pick,
        'intransitive': AttemptFormat.pick,
        'cell': AttemptFormat.pick,
        'spoken': AttemptFormat.say,
        'sayCard': AttemptFormat.say,
        'say': AttemptFormat.say,
        'hear': AttemptFormat.hear,
      };
      for (final e in expected.entries) {
        expect(formatOfTemplate(e.key), e.value, reason: e.key);
      }
      for (final t in AttemptTemplate.values) {
        if (t == AttemptTemplate.unknown) continue;
        expect(t.format, isNotNull, reason: '${t.name} names a format');
        expect(expected.containsKey(t.name), isTrue,
            reason: '${t.name} is pinned above');
      }
      expect(AttemptTemplate.unknown.format, isNull);
      expect(formatOfTemplate('futureTemplate'), isNull,
          reason: 'a later build\'s template has no format here');
    });

    test('the hear template is one this build knows', () {
      expect(kHearTemplate, 'hear');
      expect(isKnownTemplate(kHearTemplate), isTrue);
      expect(formatOfTemplate(kHearTemplate), AttemptFormat.hear);
    });

    test('pick needs 1 right answer, the other formats 3', () {
      expect(kFormatCreditsNeeded, {
        AttemptFormat.pick: 1,
        AttemptFormat.hear: 3,
        AttemptFormat.say: 3,
        AttemptFormat.write: 3,
      });
    });

    test('every probe the catalog builds names a format', () {
      final catalog = _catalog();
      expect(catalog.items, hasLength(6));
      for (final item in catalog.items) {
        for (final p in item.probes) {
          expect(p.format, isNotNull, reason: '${item.id}/${p.id}');
          expect(p.format, formatOfTemplate(p.template));
        }
      }
    });

    test('each item names the formats of its scored probes', () {
      final c = _catalog();
      expect(c.byId('w1')!.formats,
          {AttemptFormat.pick, AttemptFormat.say, AttemptFormat.write});
      expect(c.byId('made.L1.1')!.formats,
          {AttemptFormat.write, AttemptFormat.pick, AttemptFormat.say});
      expect(c.byId('made.particle.1')!.formats,
          {AttemptFormat.write, AttemptFormat.pick, AttemptFormat.say});
      expect(c.byId(conjugationItemId('te', 1))!.formats,
          {AttemptFormat.write, AttemptFormat.say});
      expect(c.byId('made.pair.1')!.formats,
          {AttemptFormat.pick, AttemptFormat.say});
      expect(c.byId(tableRowItemId('num', '1'))!.formats,
          {AttemptFormat.pick, AttemptFormat.say});
      for (final item in c.items) {
        expect(item.formats.contains(AttemptFormat.hear), isFalse,
            reason: 'no hear card is built yet');
      }
    });

    test('an attempt reads its format from its template', () {
      expect(_a(template: 'typed').format, AttemptFormat.write);
      expect(_a(template: 'choose').format, AttemptFormat.pick);
      expect(_a(template: 'sayCard').format, AttemptFormat.say);
      expect(_a(template: 'hear').format, AttemptFormat.hear);
      expect(_a(template: 'futureTemplate').format, isNull);
    });
  });

  group('credit of one answer', () {
    test('a right answer without help earns a credit', () {
      for (final t in ['typed', 'choose', 'sayCard', 'hear']) {
        expect(creditOf(_a(template: t)), AnswerCredit.earned, reason: t);
      }
    });

    test('a wrong answer without help is a miss', () {
      for (final t in ['typed', 'choose', 'sayCard', 'hear']) {
        expect(creditOf(_a(template: t, grade: Grade.wrong)), AnswerCredit.miss,
            reason: t);
      }
    });

    test('a hint earns nothing and is not a miss', () {
      expect(creditOf(_a(grade: Grade.hinted, hint: 1)), AnswerCredit.none);
      expect(creditOf(_a(grade: Grade.wrong, hint: 1)), AnswerCredit.none);
      expect(creditOf(_a(grade: Grade.wrong, hint: 2)), AnswerCredit.none,
          reason: 'the revealing rung is a reveal');
    });

    test('"Look at lesson N" earns nothing and is not a miss', () {
      // The host may log the look on an answer it has not yet downgraded.
      expect(creditOf(_a(lookedAtLesson: true)), AnswerCredit.none);
      expect(creditOf(_a(grade: Grade.wrong, lookedAtLesson: true)),
          AnswerCredit.none);
      expect(
          creditOf(_a(
              template: 'choose', grade: Grade.hinted, lookedAtLesson: true)),
          AnswerCredit.none);
    });

    test('a reveal earns nothing and is not a miss', () {
      expect(
          creditOf(_a(grade: Grade.wrong, revealed: true)), AnswerCredit.none);
      expect(creditOf(_a(grade: Grade.unscored, revealed: true)),
          AnswerCredit.none);
    });

    test('a self-graded card reveals by design, so Got it earns a credit', () {
      expect(creditOf(_a(template: 'card', selfGraded: true, revealed: true)),
          AnswerCredit.earned);
      expect(
          creditOf(_a(
              template: 'card',
              selfGraded: true,
              revealed: true,
              grade: Grade.wrong)),
          AnswerCredit.miss,
          reason: 'Missed it is a miss');
    });

    test('"Show English" is free in write and say', () {
      for (final t in ['typed', 'fill', 'cloze', 'sayCard', 'spoken']) {
        expect(
            creditOf(_a(template: t, englishShown: true)), AnswerCredit.earned,
            reason: t);
        expect(
            creditOf(_a(template: t, englishShown: true, grade: Grade.wrong)),
            AnswerCredit.miss,
            reason: t);
      }
    });

    test('"Show English" voids the credit in pick, and is not a miss', () {
      for (final t in ['choose', 'card', 'transitive', 'cell']) {
        expect(creditOf(_a(template: t, englishShown: true)), AnswerCredit.none,
            reason: t);
        expect(
            creditOf(_a(template: t, englishShown: true, grade: Grade.wrong)),
            AnswerCredit.none,
            reason: t);
      }
    });

    test('"Show English" voids the credit in hear: the meaning is its answer',
        () {
      expect(creditOf(_a(template: 'hear', englishShown: true)),
          AnswerCredit.none);
    });

    test('a second try, a spoken close, self and unscored earn nothing', () {
      expect(creditOf(_a(grade: Grade.hinted)), AnswerCredit.none,
          reason: 'a right second try');
      expect(
          creditOf(
              _a(template: 'sayCard', grade: Grade.hinted, spokenClose: true)),
          AnswerCredit.none);
      expect(creditOf(_a(grade: Grade.self)), AnswerCredit.none);
      expect(creditOf(_a(template: 'sayCard', grade: Grade.unscored)),
          AnswerCredit.none,
          reason: 'a speech failure is unscored, never wrong');
    });

    test('the Say-it track never counts (D4)', () {
      expect(creditOf(_a(template: kSayItTemplate)), AnswerCredit.none);
      expect(creditOf(_a(template: kSayItTemplate, grade: Grade.wrong)),
          AnswerCredit.none);
      expect(creditOf(_a(template: 'spoken', source: Source.sayIt)),
          AnswerCredit.none);
      expect(
          creditOf(
              _a(template: 'spoken', source: Source.sayIt, grade: Grade.wrong)),
          AnswerCredit.none);
    });

    test('only clear earns Learning or Mastery credit (PIN-3)', () {
      for (final g in Grade.values) {
        expect(creditOf(_a(grade: g)) == AnswerCredit.earned,
            earnsMasteryCredit(g),
            reason: '$g');
      }
      expect(earnsMasteryCredit(Grade.clear), isTrue);
      // The retired four-clears rule must not linger in the attempt.dart comments.
      final src = File('lib/components/pages/quiet_room_mastery/attempt.dart')
          .readAsStringSync();
      expect(src.contains('four clears'), isFalse);
      expect(src.contains('count toward the four'), isFalse);
    });

    test('the Speak widget comment no longer names the retired four clears',
        () {
      final src = File(
              'lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart')
          .readAsStringSync();
      expect(RegExp(r'(4|four) clears').hasMatch(src), isFalse);
    });

    test('no Dart file under lib names the retired clears count', () {
      // The count may be a digit or a word, in any case, with any white space before "clears".
      final retired = RegExp(r'(4|four)\s+clears', caseSensitive: false);
      final hits = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (retired.hasMatch(lines[i])) {
            hits.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      expect(hits, isEmpty);
    });

    test('legacy sources count as ordinary answers (D18)', () {
      expect(creditOf(_a(source: Source.keepSharp)), AnswerCredit.earned);
      expect(creditOf(_a(source: Source.early)), AnswerCredit.earned);
    });

    test('an unknown grade, source or template earns nothing and is no miss',
        () {
      Attempt wire(String field, String value) =>
          Attempt.fromJson({..._a(grade: Grade.wrong).toJson(), field: value});
      expect(creditOf(wire('grade', 'futureGrade')), AnswerCredit.none);
      expect(creditOf(wire('source', 'futureSource')), AnswerCredit.none);
      expect(creditOf(wire('template', 'futureTemplate')), AnswerCredit.none);
    });
  });

  group('credit per format per local day', () {
    test('a format earns at most one credit a day', () {
      final log = [
        _a(template: 'typed', day: 0),
        _a(template: 'fill', day: 0),
        _a(template: 'cloze', day: 0),
      ];
      expect(formatCredits('w1', log), {AttemptFormat.write: 1});
    });

    test('each format earns its own credit on the same day', () {
      final log = [
        _a(template: 'typed', day: 0),
        _a(template: 'choose', day: 0),
        _a(template: 'sayCard', day: 0),
        _a(template: 'hear', day: 0),
      ];
      expect(formatCredits('w1', log), {
        AttemptFormat.write: 1,
        AttemptFormat.pick: 1,
        AttemptFormat.say: 1,
        AttemptFormat.hear: 1,
      });
    });

    test('credits add up across local days', () {
      final log = [
        _a(template: 'typed', day: 0),
        _a(template: 'typed', day: 0),
        _a(template: 'typed', day: 1),
        _a(template: 'typed', day: 3),
        _a(template: 'sayCard', day: 3),
      ];
      expect(formatCredits('w1', log),
          {AttemptFormat.write: 3, AttemptFormat.say: 1});
      expect(formatCreditDays('w1', log), {
        AttemptFormat.write: {0, 1, 3},
        AttemptFormat.say: {3},
      });
    });

    test('the local day decides, not the UTC time', () {
      // Two answers in one UTC day, logged on two local days, earn two credits.
      final a = _a(template: 'typed', day: 5);
      final b = Attempt.fromJson({...a.toJson(), 'localDay': 6});
      expect(a.atUtc, b.atUtc);
      expect(formatCredits('w1', [a, b]), {AttemptFormat.write: 2});
    });

    test('help, misses and other items add no credit', () {
      final log = [
        _a(template: 'typed', day: 0, grade: Grade.hinted, hint: 1),
        _a(template: 'typed', day: 1, grade: Grade.wrong),
        _a(template: 'typed', day: 2, lookedAtLesson: true),
        _a(template: 'choose', day: 2, englishShown: true),
        _a(template: 'typed', day: 3, item: 'w2'),
        _a(template: kSayItTemplate, day: 4),
        _a(template: 'typed', day: 5, revealed: true, grade: Grade.wrong),
      ];
      expect(formatCredits('w1', log), isEmpty);
    });

    test('a help on the day keeps that day\'s earlier credit', () {
      final log = [
        _a(template: 'typed', day: 0),
        _a(template: 'typed', day: 0, grade: Grade.wrong, revealed: true),
      ];
      expect(formatCredits('w1', log), {AttemptFormat.write: 1});
    });

    test('the formats earned on a day are the ones extra practice skips', () {
      final log = [
        _a(template: 'typed', day: 0),
        _a(template: 'choose', day: 1),
        _a(template: 'sayCard', day: 1, grade: Grade.hinted, hint: 1),
        _a(template: 'hear', day: 1, item: 'w2'),
      ];
      expect(formatsEarnedOn('w1', log, 0), {AttemptFormat.write});
      expect(formatsEarnedOn('w1', log, 1), {AttemptFormat.pick});
      expect(formatsEarnedOn('w1', log, 2), isEmpty);
    });
  });

  group('the help marks on the wire', () {
    test('written only when set, so an older record writes back unchanged', () {
      final plain = _a();
      expect(plain.toJson().containsKey('lookedAtLesson'), isFalse);
      expect(plain.toJson().containsKey('englishShown'), isFalse);
      final back = Attempt.fromJson(plain.toJson());
      expect(back.toJson(), plain.toJson());
      expect([back.lookedAtLesson, back.englishShown], [false, false]);
      expect(back.extra, isEmpty);
    });

    test('a set mark round-trips and is part of the answer', () {
      final a = _a(lookedAtLesson: true, englishShown: true);
      final j = a.toJson();
      expect([j['lookedAtLesson'], j['englishShown']], [true, true]);
      final back = Attempt.fromJson(j);
      expect([back.lookedAtLesson, back.englishShown], [true, true]);
      expect(back.extra, isEmpty, reason: 'both are known fields');
      expect(back, a);
      final unmarked = Attempt.fromJson(Map.of(j)
        ..remove('lookedAtLesson')
        ..remove('englishShown'));
      expect(unmarked == a, isFalse);
      expect(a == unmarked, isFalse);
    });

    test('the marks come before the event fields', () {
      final a = _a(lookedAtLesson: true, englishShown: true)
          .withEvent(eventId: 'e1', deviceId: 'd1');
      final keys = a.toJson().keys.toList();
      expect(keys.sublist(keys.length - 2), ['eventId', 'deviceId']);
      expect(keys.indexOf('lookedAtLesson') < keys.indexOf('eventId'), isTrue);
    });
  });
}
