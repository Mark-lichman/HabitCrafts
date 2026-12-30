// The export file and unknown values (plan 2026-11-30, Task 1, D3, End state 1).
//
// A record that holds an event of a kind a later build writes, or an attempt with a grade,
// source or template a later build writes, exports it under its raw name and reads it back
// unchanged. A line type this build does not know never refuses the file: a line with an
// event's shape is kept as that unknown event, and any other line is skipped. The store-level
// round trips (every store, a reopen) are in test/jp_store_test.dart.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';

import 'support/lesson_file.dart';

final t0 = DateTime.utc(2026, 3, 2, 12);
DateTime at(int day, [int minute = 0]) =>
    t0.add(Duration(days: day, minutes: minute));

Attempt answer(int day, {Map<String, dynamic> raw = const {}}) =>
    Attempt.fromJson({
      ...Attempt(
        itemId: 'mari.L31.3',
        probeId: 'p0',
        template: 'choose',
        production: false,
        selfGraded: false,
        atUtc: at(day),
        localDay: day,
        grade: Grade.clear,
        rating: fsrsRatingFor(Grade.clear),
        wasDue: true,
        source: Source.review,
        sessionId: 's$day',
      ).toJson(),
      ...raw,
      'eventId': 'attempt-$day',
      'deviceId': 'phone-next',
    });

JpEvent unknownEvent(
        String wire, String id, DateTime atUtc, Map<String, dynamic> body) =>
    JpEvent.fromFirestore({
      'eventId': id,
      'deviceId': 'phone-next',
      'atUtc': atUtc.toIso8601String(),
      'kind': wire,
      'body': body,
    });

List<Map<String, dynamic>> linesOf(String text) => [
      for (final l in const LineSplitter().convert(text))
        jsonDecode(l) as Map<String, dynamic>
    ];

void main() {
  group('unknown event kinds in the export (D3)', () {
    final studied = unknownEvent('futureKind', 'e-studied', at(1),
        {'lessonKind': 'words', 'lesson': 31, 'on': true});
    final goal = unknownEvent('goal', 'e-goal', at(2), {
      'name': 'Order at a restaurant',
      'items': ['a', 'b'],
      'deep': {'n': 1}
    });
    final last = JpEvent(
        eventId: 'e-last',
        deviceId: 'web',
        atUtc: at(3),
        kind: JpEventKind.lastLesson,
        body: {'lessonId': 'L26'});
    final log = StudyLog.resolved(events: [goal, last, studied]);

    test('an unknown event is written as an event line under its raw name', () {
      final lines = linesOf(encodeStudyExport(log, exportedAt: at(10)));
      expect(lines.first['events'], 3, reason: 'counted with the event lines');
      final events = lines.skip(1).toList();
      expect([
        for (final j in events) j['type']
      ], [
        'futureKind',
        'goal',
        'last_lesson'
      ], reason: 'event order');
      expect(events.first, {
        'type': 'futureKind',
        'eventId': 'e-studied',
        'deviceId': 'phone-next',
        'atUtc': at(1).toIso8601String(),
        'body': {'lessonKind': 'words', 'lesson': 31, 'on': true},
      });
    });

    test(
        'it reads back as the same unknown event, and re-exports byte for byte',
        () {
      final text = encodeStudyExport(log, exportedAt: at(10));
      final back = decodeStudyExport(text);
      expect(back.events.length, 3);
      for (final e in [studied, goal]) {
        final got = back.events.singleWhere((x) => x.eventId == e.eventId);
        expect(got.kind, JpEventKind.unknown);
        expect(got.wire, e.wire);
        expect(got.sameContent(e), isTrue);
      }
      expect(back.notes, isEmpty, reason: 'an unknown event moves no note');
      expect(back.discuss, isEmpty);
      expect(encodeStudyExport(back, exportedAt: at(10)), text);
    });

    test('a line type with no event shape is skipped, never refused', () {
      final good = encodeStudyExport(log, exportedAt: at(10));
      for (final extra in [
        '{"type":"mystery"}',
        '{"type":"mystery","body":{"a":1}}',
        '{"type":"mystery","eventId":"x","atUtc":"later","body":{}}',
        '{"type":7,"eventId":"x","atUtc":"2026-01-01T00:00:00.000Z","body":{}}',
        '{"noType":true}',
      ]) {
        final back = decodeStudyExport('$good$extra\n');
        expect(back.events.length, 3, reason: extra);
      }
    });

    test('an event-shaped line of an unknown type from another file is kept',
        () {
      final header = jsonEncode({
        'format': kStudyExportFormat,
        'version': kStudyExportVersion,
        'exportedAtUtc': at(10).toIso8601String(),
        'attempts': 0,
        'seeds': 0,
        'notes': 0,
        'discuss': 0,
        'events': 1,
      });
      final line = jsonEncode({
        'type': 'future_check',
        'eventId': 'e-check',
        'atUtc': at(4).toIso8601String(),
        'body': {'itemId': 'x', 'day': 9},
      });
      final back = decodeStudyExport('$header\n$line\n');
      final e = back.events.single;
      expect([e.kind, e.wire, e.eventId, e.deviceId],
          [JpEventKind.unknown, 'future_check', 'e-check', null]);
      expect(e.body, {'itemId': 'x', 'day': 9});
    });
  });

  group('unknown grade, source and template values in the export (D3)', () {
    test('an attempt line keeps its raw values through export and import', () {
      final attempts = [
        answer(1),
        answer(2, raw: {'grade': 'futureGrade'}),
        answer(3, raw: {'source': 'futureSource'}),
        answer(4, raw: {'template': 'futureTemplate'}),
      ];
      final text =
          encodeStudyExport(StudyLog(attempts: attempts), exportedAt: at(10));
      final lines = linesOf(text).skip(1).toList();
      expect([for (final j in lines) j['grade']],
          ['clear', 'futureGrade', 'clear', 'clear']);
      expect([for (final j in lines) j['source']],
          ['review', 'review', 'futureSource', 'review']);
      expect([for (final j in lines) j['template']],
          ['choose', 'choose', 'choose', 'futureTemplate']);
      final back = decodeStudyExport(text);
      expect(back.attempts, attempts);
      expect([for (final a in back.attempts) a.hasUnknownValue],
          [false, true, true, true]);
      expect(back.attempts[1].grade, Grade.unknown);
      expect(back.attempts[2].source, Source.unknown);
      expect(back.attempts[3].templateKind, AttemptTemplate.unknown);
      expect(encodeStudyExport(back, exportedAt: at(10)), text);
    });

    test('an attempt line keeps a body field this build does not know (#261)',
        () {
      final attempts = [
        answer(1),
        answer(2, raw: {
          'futureField': 'kept',
          'futureNested': {'n': 1}
        }),
      ];
      final text =
          encodeStudyExport(StudyLog(attempts: attempts), exportedAt: at(10));
      final lines = linesOf(text).skip(1).toList();
      expect([for (final j in lines) j['futureField']], [null, 'kept']);
      expect(lines[1]['futureNested'], {'n': 1});
      final back = decodeStudyExport(text);
      expect(back.attempts, attempts);
      expect(back.attempts[0].extra, isEmpty,
          reason: 'the line type never joins the attempt');
      expect(back.attempts[1].extra, {
        'futureField': 'kept',
        'futureNested': {'n': 1}
      });
      expect(back.attempts[1].hasUnknownValue, isFalse);
      expect(encodeStudyExport(back, exportedAt: at(10)), text);
    });

    test(
        'an attempt whose unknown fields hold a type field still exports and '
        'imports as an attempt line', () {
      final attempt = answer(2, raw: {'type': 'later', 'futureField': 'kept'});
      expect(attempt.extra['type'], 'later',
          reason: 'the attempt carries a body field named type');
      expect(attempt.toJson()['type'], 'later',
          reason: 'the store and sync body keeps it: only the export drops it');
      final text =
          encodeStudyExport(StudyLog(attempts: [attempt]), exportedAt: at(10));
      final lines = linesOf(text).skip(1).toList();
      expect(lines.single['type'], 'attempt',
          reason: 'the line type wins over the body field');
      expect(lines.single['futureField'], 'kept');
      expect(const LineSplitter().convert(text)[1],
          startsWith('{"type":"attempt",'),
          reason: 'the line type keeps its first place in the line');
      final back = decodeStudyExport(text);
      expect(back.attempts.length, 1, reason: 'import keeps the attempt line');
      final read = back.attempts.single;
      expect(read.itemId, attempt.itemId);
      expect(read.eventId, attempt.eventId);
      expect(read.extra, {'futureField': 'kept'},
          reason: 'the line type never joins the attempt');
      expect(encodeStudyExport(back, exportedAt: at(10)), text);
    });

    test(
        'the lesson on the export line type names greps that still hit the '
        'source', () {
      final lesson = lessonFile('attempt-extra-map-compares-by-key-'
              'order-and-can-shadow-the-export-line-type')
          .readAsStringSync();
      final verify = const LineSplitter()
          .convert(lesson)
          .where((line) => line.startsWith('Verify before acting:'))
          .single;
      final greps = {
        for (final m in RegExp(r'`([^`]+)` in `([^`]+)`').allMatches(verify))
          m.group(2)!: m.group(1)!
      };
      const exportPath =
          'lib/components/pages/quiet_room_mastery/study_export.dart';
      // Only the export grep is pinned: it names a fix that should persist. The lesson's
      // other greps name the open key order hazard, which a later fix may remove.
      expect(greps.keys, contains(exportPath));
      expect(File(exportPath).readAsStringSync(), contains(greps[exportPath]),
          reason:
              'the lesson says to grep ${greps[exportPath]} in $exportPath');
      expect(greps[exportPath], "..['type'] = 'attempt'",
          reason: 'the grep names the fix, not the line the hazard also had');
      expect(lesson, isNot(contains("writes `{'type': 'attempt'")),
          reason: 'the lesson no longer states the hazard as open');
      expect(lesson, isNot(contains('runs both greps')),
          reason: 'this test runs the export grep only, so the lesson must '
              'not promise that a moved attempt.dart literal fails the suite');
    });
  });
}
