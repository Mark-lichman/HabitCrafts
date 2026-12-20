// The Dart reader of the lean records parses the pipeline's own fixture in place (plan
// 2026-12-16-lessons-and-learning-tree, Task 4). The fixture is
// pipeline/jp/tests/fixtures/course/jp_lessons_lean.json, which lean.py's tests read too,
// so the two readers share one file and never drift to two copies.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

Map<String, Object?> _raw() =>
    json.decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>;

void main() {
  test('the fixture is read from the pipeline folder, with no copy under test/',
      () {
    expect(
        kLeanFixturePath, 'pipeline/jp/tests/fixtures/course/$kCourseLeanFile');
    expect(File(kLeanFixturePath).existsSync(), isTrue);
    final copies = Directory('test')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith(kCourseLeanFile));
    expect(copies, isEmpty);
  });

  group('the lean fixture', () {
    late LeanDoc doc;
    late List<Map<String, Object?>> rawSheets;

    setUp(() {
      final raw = _raw();
      doc = LeanDoc.fromJson(raw);
      rawSheets = (raw['sheets']! as List).cast<Map<String, Object?>>();
    });

    test('parses every sheet in file order', () {
      expect(doc.sheets.map((s) => s.id), rawSheets.map((s) => s['id']));
      expect(doc.sheets.map((s) => s.title), rawSheets.map((s) => s['title']));
    });

    test('keeps every item field', () {
      for (final (k, sheet) in doc.sheets.indexed) {
        final raw = (rawSheets[k]['items']! as List).cast<Map>();
        expect(sheet.items.length, raw.length);
        for (final (n, item) in sheet.items.indexed) {
          expect(item.kind, raw[n]['kind']);
          expect(item.surface, raw[n]['surface']);
          expect(item.kana, raw[n]['kana']);
          expect(item.en, raw[n]['en']);
          expect(item.id, raw[n]['id']);
          expect(item.image, raw[n]['image']);
        }
      }
    });

    test('joins an item to its picture by the picture stem, else its id', () {
      final items = doc.sheets.first.items;
      expect(items[0].itemId('L02'), 'L02_00');
      expect(items[0].picture, 'L02_00.webp');
      expect(items[2].itemId('L02'), 'w.nomu');
      expect(items[2].picture, isNull);
    });

    test('splits each example into tiles at its spaces, with readings', () {
      final e = doc.sheets.first.examples.first;
      expect(e.text, '水{みず}を 飲{の}みます。');
      expect(e.en, 'I drink water.');
      expect(e.speaker, isNull);
      expect(e.tiles, ['水を', '飲みます。']);
      expect(e.plain, '水を 飲みます。');
      expect(e.kana, 'みずを のみます。');
      final speakers = doc.sheets.first.examples.map((e) => e.speaker);
      expect(speakers, [null, null, 'staff', 'you', null]);
    });

    test('keeps each pattern and its key', () {
      final p = doc.sheets.first.patterns;
      expect(p.map((p) => p.key), ['を', 'んです']);
      expect(p.first.pattern, 'N を V ます');
      expect(p.first.explain, 'を marks the thing the verb acts on.');
      expect(doc.sheets.last.patterns, isEmpty);
    });

    test('keeps each table, its cells and its marked cells', () {
      final t = doc.sheets.first.tables.single;
      expect(t.title, 'Counting long things and flat things');
      expect(t.cells.first, ['', 'ほん', 'まい']);
      expect(t.cells, hasLength(4));
      expect(t.marked, [(1, 1), (3, 1)]);
    });
  });

  group('contract v2 (D13, PIN-13)', () {
    test('a v1 record reads every v2 field as absent', () {
      final doc = LeanDoc.fromJson(_raw());
      final sheet = doc.sheets.first;
      expect(sheet.notes, isEmpty);
      final item = sheet.items.first;
      expect(item.from, isNull);
      expect(item.wordClass, isNull);
      expect(item.on, isEmpty);
      expect(item.kun, isEmpty);
      expect(item.strokes, isNull);
      expect(item.variants, isEmpty);
      expect(item.parent, isNull);
      expect(item.pictureBox, isNull);
      final e = sheet.examples.first;
      expect([e.from, e.wrong, e.why, e.wrongPlain], everyElement(isNull));
      expect(sheet.patterns.first.keys, isEmpty);
      expect(sheet.patterns.first.allKeys, ['を']);
      final t = sheet.tables.single;
      expect((t.labelRows, t.labelCols), (1, 1));
      expect(t.reasons, isEmpty);
    });

    test('parses every v2 field', () {
      final raw = _raw();
      final sheet = (raw['sheets']! as List).first as Map<String, Object?>;
      sheet['notes'] = ['を marks the object.'];
      final items = (sheet['items']! as List).cast<Map<String, Object?>>();
      items[2].addAll({'class': 'u-verb', 'from': 'romaji'});
      items[4].addAll({
        'parent': '水',
        'picture': {
          'page': 2,
          'box': [0.1, 0.2, 0.4, 1],
        },
      });
      items[5]['variants'] = ['ぽん', 'ぼん'];
      items.add({
        'kind': 'kanji',
        'surface': '日',
        'kana': 'ひ',
        'en': 'sun; day',
        'on': ['ニチ', 'ジツ'],
        'kun': ['ひ', 'か'],
        'strokes': 4,
      });
      (sheet['examples']! as List).add({
        'text': '映画館{えいがかん}へ 行{い}きました。',
        'en': 'I went to the cinema.',
        'from': 'picture',
        'wrong': '映画館{えいがかん}を 行{い}きました。',
        'why': '行く takes へ or に, not を.',
      });
      ((sheet['patterns']! as List).first as Map)['keys'] = ['で'];
      final table = (sheet['tables']! as List).first as Map;
      table['labelRows'] = 1;
      table['labelCols'] = 2;
      table['marked'] = [
        [1, 2, 'ぽん after い'],
        [3, 2],
      ];

      final doc = LeanDoc.fromJson(raw).sheets.first;
      expect(doc.notes, ['を marks the object.']);
      expect(doc.items[2].wordClass, 'u-verb');
      expect(doc.items[2].from, 'romaji');
      expect(doc.items[4].parent, '水');
      expect(doc.items[4].pictureBox!.page, 2);
      expect(doc.items[4].pictureBox!.box, [0.1, 0.2, 0.4, 1.0]);
      expect(doc.items[5].variants, ['ぽん', 'ぼん']);
      final kanji = doc.items.last;
      expect(kanji.isKanji, isTrue);
      expect(kanji.on, ['ニチ', 'ジツ']);
      expect(kanji.kun, ['ひ', 'か']);
      expect(kanji.strokes, 4);
      expect(kanji.itemId('L02'), 'L02.kanji:日');
      final correction = doc.examples.last;
      expect(correction.from, 'picture');
      expect(correction.wrong, '映画館{えいがかん}を 行{い}きました。');
      expect(correction.wrongPlain, '映画館を 行きました。');
      expect(correction.why, '行く takes へ or に, not を.');
      expect(doc.patterns.first.keys, ['で']);
      expect(doc.patterns.first.allKeys, ['を', 'で']);
      final t = doc.tables.single;
      expect((t.labelRows, t.labelCols), (1, 2));
      expect(t.marked, [(1, 2), (3, 2)]);
      expect(t.reasons, {(1, 2): 'ぽん after い'});
    });

    test('refuses a mark of four elements or with a reason that is not text',
        () {
      for (final mark in [
        [1, 1, 'why', 'more'],
        [1, 1, 3],
        [1],
      ]) {
        final raw = _raw();
        final sheet = (raw['sheets']! as List).first as Map<String, Object?>;
        ((sheet['tables']! as List).first as Map)['marked'] = [mark];
        expect(() => LeanDoc.fromJson(raw), throwsFormatException,
            reason: '$mark');
      }
    });
  });

  group('the reader', () {
    test('keeps an unknown field and an unknown kind opaque', () {
      final raw = _raw();
      final sheets = (raw['sheets']! as List).cast<Map<String, Object?>>();
      final items =
          (sheets.first['items']! as List).cast<Map<String, Object?>>();
      items.first['later'] = 'a field a later contract writes';
      items[1]['kind'] = 'phrase-of-a-later-build';
      final doc = LeanDoc.fromJson(raw);
      expect(doc.sheets.first.items.first.raw['later'],
          'a field a later contract writes');
      expect(doc.sheets.first.items[1].kind, 'phrase-of-a-later-build');
    });

    test('refuses records with no sheets list, naming the field', () {
      expect(
          () => LeanDoc.fromJson({'sheets': 3}),
          throwsA(isA<FormatException>()
              .having((e) => e.message, 'message', contains('sheets'))));
    });

    test('refuses an item with no kana, naming the sheet', () {
      final raw = _raw();
      final sheets = (raw['sheets']! as List).cast<Map<String, Object?>>();
      ((sheets.first['items']! as List).first as Map).remove('kana');
      expect(
          () => LeanDoc.fromJson(raw),
          throwsA(isA<FormatException>()
              .having((e) => e.message, 'message', contains('L02'))));
    });
  });
}
