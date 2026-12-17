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
