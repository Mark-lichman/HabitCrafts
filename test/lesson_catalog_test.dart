// Tests for the lesson catalog (plan 2026-11-28-habitcrafts-standards-hardening, Task 2).
//
// The catalog loads the real `assets/lessons/` files through the test binding, so a field the
// pipeline renames or drops fails here before a lesson screen renders it blank. Each group
// pins the fields one of today's parsers reads: the lesson, library, practice and item
// catalog code for `jp_lessons.json`, and the study kit and item catalog for
// `jp_grammar.json`. Counts are measured from the raw files on each run, never hard-coded.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// A bundle that fails its first [failures] loads, then reads the real file.
class _FlakyBundle extends CachingAssetBundle {
  _FlakyBundle(this.failures);

  int failures;
  int loads = 0;

  @override
  Future<ByteData> load(String key) async {
    loads++;
    if (failures > 0) {
      failures--;
      throw StateError('asset missing: $key');
    }
    return rootBundle.load(key);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final data = await load(key);
    return utf8.decode(data.buffer.asUint8List());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rawLessons = _read('assets/lessons/jp_lessons.json');
  final rawGrammar = _read('assets/lessons/jp_grammar.json');

  setUp(LessonCatalog.resetForTest);

  group('jp_lessons.json', () {
    late JpLessonsDoc doc;
    setUp(() async => doc = await LessonCatalog.lessons());

    test('has lessons and words, counted against the raw file', () {
      final rawList = rawLessons['lessons'] as List;
      expect(doc.lessons, isNotEmpty);
      expect(doc.lessons.length, rawList.length);
      final words = [for (final l in doc.lessons) ...l.items];
      expect(words, isNotEmpty);
      expect(
          words.length,
          rawList.fold<int>(
              0, (n, l) => n + ((l as Map)['items'] as List).length));
      expect(doc.itemCount, words.length);
    });

    test('the library card fields: course, lesson count, item count', () {
      expect(doc.course, isNotEmpty);
      expect(doc.course, rawLessons['course']);
      expect(doc.itemCount, rawLessons['itemCount']);
    });

    test('the lesson page fields: lesson numbers and missing lessons', () {
      for (final l in doc.lessons) {
        expect(l.lesson, greaterThan(0));
      }
      expect(doc.missingLessons,
          (rawLessons['missingLessons'] as List).cast<int>());
      expect(doc.lessonByNumber(doc.lessons.first.lesson),
          same(doc.lessons.first));
      expect(doc.lessonByNumber(-1), isNull);
    });

    test('every word has the id, kana and gloss each parser reads', () {
      for (final w in doc.words) {
        expect(w.id, isNotEmpty);
        expect(w.kana, isNotEmpty, reason: w.id);
        expect(w.gloss, isNotEmpty, reason: w.id);
      }
    });

    test('the optional word fields match the raw file, word by word', () {
      final raw = [
        for (final l in rawLessons['lessons'] as List)
          for (final i in (l as Map)['items'] as List) i as Map<String, dynamic>
      ];
      final words = doc.words.toList();
      expect(words.length, raw.length);
      for (var n = 0; n < raw.length; n++) {
        final r = raw[n];
        final w = words[n];
        expect(w.id, r['id']);
        expect(w.image, r['image']);
        expect(w.kanji, (r['kanji'] as List? ?? const []).cast<String>());
        expect(w.speech, (r['speech'] as List? ?? const []).cast<String>());
        expect(w.context, r['context']);
        expect(w.verbGroup, r['verbGroup']);
        expect(w.groupUncertain, r['groupUncertain']);
        expect(w.isGroupUncertain, r['groupUncertain'] == true);
        expect(w.intransitive, r['intransitive']);
        expect(w.dictionary, r['dictionary']);
        expect(w.teForm, r['teForm']);
        expect(w.toJson(), r, reason: 'the map view Task 7 hands to old code');
      }
      // The optional fields are not all absent: each parser has data to read.
      expect(words.where((w) => w.image != null), isNotEmpty);
      expect(words.where((w) => w.kanji.isNotEmpty), isNotEmpty);
      expect(words.where((w) => w.speech.isNotEmpty), isNotEmpty);
      expect(words.where((w) => w.verbGroup != null), isNotEmpty);
      expect(words.where((w) => w.context != null), isNotEmpty);
    });

    test(
        'a word id is its image stem, else its own id, as the item catalog keys it',
        () {
      for (final w in doc.words) {
        final image = w.image;
        if (image == null || image.isEmpty) {
          expect(w.itemId, w.id);
        } else {
          expect(image, endsWith('/${w.itemId}.webp'));
        }
      }
    });

    test('no word field in the file is left untyped', () {
      const typed = {
        'id',
        'kana',
        'gloss',
        'image',
        'kanji',
        'speech',
        'context',
        'verbGroup',
        'groupUncertain',
        'intransitive',
        'dictionary',
        'teForm',
      };
      for (final l in rawLessons['lessons'] as List) {
        for (final i in (l as Map)['items'] as List) {
          expect(typed, containsAll((i as Map).keys), reason: '${i['id']}');
        }
      }
    });
  });

  group('jp_grammar.json', () {
    late JpGrammarDoc doc;
    setUp(() async => doc = await LessonCatalog.grammar());

    test('has grammar lessons and points, counted against the raw file', () {
      final rawList = rawGrammar['grammar'] as List;
      expect(doc.lessons, isNotEmpty);
      expect(doc.lessons.length, rawList.length);
      final points = [for (final l in doc.lessons) ...l.points];
      expect(points, isNotEmpty);
      expect(
          points.length,
          rawList.fold<int>(
              0, (n, l) => n + ((l as Map)['points'] as List).length));
      expect(doc.raw, rawGrammar, reason: 'the decoded map old callers read');
    });

    test('the grammar point fields the item catalog reads', () {
      for (final l in doc.lessons) {
        expect(l.lesson, greaterThan(0));
        for (final p in l.points) {
          expect(p.id, isNotEmpty);
          expect(p.pattern, isNotEmpty, reason: p.id);
          for (final q in p.practice) {
            expect(q.kind, isNotEmpty, reason: p.id);
            expect(q.prompt, isNotEmpty, reason: p.id);
            expect(q.answer, isNotEmpty, reason: p.id);
          }
          for (final e in p.examples) {
            expect(e.jp, isNotEmpty, reason: p.id);
          }
        }
      }
      final points = [for (final l in doc.lessons) ...l.points];
      expect(points.where((p) => p.practice.isNotEmpty), isNotEmpty);
      expect(points.where((p) => p.examples.isNotEmpty), isNotEmpty);
      expect(points.where((p) => p.prereqs.isNotEmpty), isNotEmpty);
    });

    test('the practice fields the study kit answer matcher reads', () {
      final raw = [
        for (final l in rawGrammar['grammar'] as List)
          for (final p in (l as Map)['points'] as List)
            for (final q in ((p as Map)['practice'] as List? ?? const []))
              q as Map<String, dynamic>
      ];
      final typed = [
        for (final l in doc.lessons)
          for (final p in l.points) ...p.practice
      ];
      expect(typed.length, raw.length);
      for (var n = 0; n < raw.length; n++) {
        final r = raw[n];
        final q = typed[n];
        expect(q.answer, r['answer']);
        expect(q.accepted, (r['accepted'] as List? ?? const []).cast<String>());
        expect(q.answerRuby, r['answer_ruby']);
        expect(q.acceptedRuby,
            (r['accepted_ruby'] as List? ?? const []).cast<String>());
        expect(q.raw, r);
      }
    });

    test('the particle fields the item catalog reads', () {
      expect(doc.particles, isNotEmpty);
      for (final p in doc.particles) {
        expect(p.id, isNotEmpty);
        expect(p.expression, isNotEmpty, reason: p.id);
        final cloze = p.cloze;
        if (cloze != null) {
          expect(cloze.prompt, isNotEmpty, reason: p.id);
          expect(cloze.answer, isNotEmpty, reason: p.id);
        }
      }
      expect(doc.particles.where((p) => p.cloze != null), isNotEmpty);
      expect(doc.particles.where((p) => p.taughtIn.isNotEmpty), isNotEmpty);
      expect(doc.particles.where((p) => p.sentences.length > 1), isNotEmpty);
    });

    test('the pair rows match their verb_pair catalog rows', () {
      expect(doc.pairs, isNotEmpty);
      final rows = [
        for (final c in doc.catalog)
          if (c.type == 'verb_pair') c
      ];
      expect(rows.length, doc.pairs.length);
      for (var i = 0; i < rows.length; i++) {
        final p = doc.pairs[i];
        expect(p.intransitive, isNotEmpty);
        expect(p.transitive, isNotEmpty);
        expect(rows[i].title, '${p.intransitive} / ${p.transitive}');
        expect(rows[i].id, isNotEmpty);
      }
    });

    test('the reference table fields the item catalog reads', () {
      expect(doc.reference, isNotEmpty);
      for (final t in doc.reference) {
        expect(t.id, isNotEmpty);
        expect(t.title, isNotEmpty, reason: t.id);
        expect(t.rows, isNotEmpty, reason: t.id);
        expect(t.cells, isNotEmpty, reason: t.id);
        for (final c in t.cells) {
          expect(t.rows, contains(c.row), reason: t.id);
          expect(c.col, isNotEmpty, reason: t.id);
          expect(c.reading, isNotEmpty, reason: t.id);
          expect(c.mark, isNotEmpty, reason: t.id);
        }
      }
    });

    test('the conjugation fields the item catalog reads', () {
      final c = doc.conjugation;
      expect(c.forms, isNotEmpty);
      expect(c.verbs, isNotEmpty);
      for (final v in c.verbs) {
        expect(v.dictionary, isNotEmpty);
        expect(const [1, 2, 3], contains(v.group), reason: v.dictionary);
      }
      final rawVerbs = ((rawGrammar['conjugation'] as Map)['verbs'] as List)
          .cast<Map<String, dynamic>>();
      for (var i = 0; i < rawVerbs.length; i++) {
        for (final form in c.forms) {
          expect(c.verbs[i].form(form), rawVerbs[i][form] as String? ?? '');
        }
      }
    });
  });

  group('the loader', () {
    test('parses each file once and caches it', () async {
      final a = await LessonCatalog.lessons();
      final b = await LessonCatalog.lessons();
      expect(identical(a, b), isTrue);
      final g = await LessonCatalog.grammar();
      final h = await LessonCatalog.grammar();
      expect(identical(g, h), isTrue);
    });

    test('a failed load is not cached, so the next call retries', () async {
      final bundle = _FlakyBundle(1);
      await expectLater(
          LessonCatalog.lessons(bundle: bundle), throwsA(anything));
      final doc = await LessonCatalog.lessons(bundle: bundle);
      expect(doc.lessons, isNotEmpty);
      expect(bundle.loads, 2);
    });

    test('a malformed file throws a FormatException naming the field', () {
      expect(
          () => JpLessonsDoc.fromJson({
                'course': 'x',
                'lessons': [
                  {
                    'lesson': 2,
                    'items': [
                      {'kana': 'ほん', 'gloss': 'book'}
                    ]
                  }
                ]
              }),
          throwsA(isA<FormatException>()
              .having((e) => e.message, 'message', contains('id'))));
    });
  });
}
